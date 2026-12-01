import AppKit
import IOKit
import NadaCore
import WebKit

final class SyncModule: BrowserModule {
    private static let themesFolder = URL.homeDirectory.appending(path: ".config/nada/themes")
    private static let preferenceKeys = ["search.engine", "adblock.disabled", "vimkeys.disabled"]

    private let library: Library
    private let extensions: ExtensionsModule
    private let reloadConfig: () -> Void
    private let preferencesChanged: () -> Void
    private var status: SyncStatus
    private var running = false
    private var again = false
    private var retry = false
    private var applying = false
    private var pending: DispatchWorkItem?
    private var watcher: DispatchSourceFileSystemObject?
    private var activation: NSObjectProtocol?

    init(library: Library, extensions: ExtensionsModule, reloadConfig: @escaping () -> Void, preferencesChanged: @escaping () -> Void) {
        self.library = library
        self.extensions = extensions
        self.reloadConfig = reloadConfig
        self.preferencesChanged = preferencesChanged
        status = Self.disabled ? .off : .waiting
        library.onChange = { [weak self] in self?.syncSoon() }
        extensions.onChange = { [weak self] in self?.syncSoon() }
        activation = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.sync(retrying: true) }
    }

    private static var disabled: Bool {
        UserDefaults.standard.bool(forKey: "sync.disabled")
    }

    private var gap: ExtensionGap {
        get {
            ExtensionGap(
                missing: Set(UserDefaults.standard.stringArray(forKey: "sync.extensions.missing") ?? []),
                leftover: Set(UserDefaults.standard.stringArray(forKey: "sync.extensions.leftover") ?? [])
            )
        }
        set {
            UserDefaults.standard.set(newValue.missing.sorted(), forKey: "sync.extensions.missing")
            UserDefaults.standard.set(newValue.leftover.sorted(), forKey: "sync.extensions.leftover")
        }
    }

    var commands: [ModuleCommand] {
        []
    }

    var settings: [Setting] {
        [Setting(id: "sync", title: "Sincronización", value: status.label(now: Date()))]
    }

    func configure(_ configuration: WKWebViewConfiguration) {}

    func run(_ commandID: String) {}

    func changeSetting(_ settingID: String) {
        UserDefaults.standard.set(!Self.disabled, forKey: "sync.disabled")
        if Self.disabled {
            status = .off
        } else {
            status = .waiting
            sync()
        }
    }

    func syncSoon() {
        guard !applying else { return }
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.sync() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: work)
    }

    func sync(retrying: Bool = false) {
        pending?.cancel()
        retry = retry || retrying
        guard !Self.disabled else {
            status = .off
            return
        }
        guard !running else {
            again = true
            return
        }
        guard let folder = prepareFolder() else { return }
        running = true
        let installed: Set<String>
        let current: SyncSnapshot
        do {
            installed = try Self.readable(ExtensionsModule.folder) { _ in try extensions.installedStoreExtensions }
            current = try currentSnapshot(installed: installed)
        } catch {
            fail("No se puede leer \(error.path)")
            return finish()
        }
        guard let wanted = exchange(in: folder, current: current) else { return finish() }
        let attempt = gap.attempt(wanted: wanted, retrying: retry)
        retry = false
        gap = ExtensionGap(wanted: wanted, installed: installed)
        guard attempt != installed else { return report() }
        Task { @MainActor in
            await extensions.sync(installed: attempt)
            if let after = try? extensions.installedStoreExtensions {
                gap = gap.remaining(installed: after)
            }
            report()
        }
    }

    private func report() {
        if !gap.missing.isEmpty {
            fail("No se pudo instalar \(gap.missing.sorted().joined(separator: ", "))")
        }
        finish()
    }

    private func finish() {
        running = false
        if again {
            again = false
            sync()
        }
    }

    private func fail(_ message: String) {
        status = .failed(message)
        NSLog("Sincronización: %@", message)
    }

    private func prepareFolder() -> URL? {
        let folder: URL
        if let path = ProcessInfo.processInfo.environment["NADA_SYNC_FOLDER"] {
            folder = URL(fileURLWithPath: path)
        } else {
            let drive = URL.homeDirectory.appending(path: "Library/Mobile Documents/com~apple~CloudDocs")
            guard FileManager.default.fileExists(atPath: drive.path) else {
                fail("iCloud Drive no está activado")
                return nil
            }
            folder = drive.appending(path: "Nada")
        }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            fail("No se puede escribir en \(folder.path)")
            return nil
        }
        watch(folder)
        return folder
    }

    private func watch(_ folder: URL) {
        guard watcher == nil else { return }
        let descriptor = open(folder.path, O_EVTONLY)
        guard descriptor >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descriptor, eventMask: .write, queue: .main)
        source.setEventHandler { [weak self] in self?.syncSoon() }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        watcher = source
    }

    private func exchange(in folder: URL, current: SyncSnapshot) -> Set<String>? {
        status = .waiting
        guard let device = Self.deviceID else {
            fail("No se puede identificar este Mac")
            return nil
        }
        let own = folder.appending(path: "\(device).json")
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in names where name.hasPrefix(".") && name.hasSuffix(".json.icloud") {
            try? FileManager.default.startDownloadingUbiquitousItem(at: folder.appending(path: String(name.dropFirst().dropLast(7))))
        }
        guard !names.contains(".\(device).json.icloud"), Self.isDownloaded(own) else { return nil }
        var ownData: Data?
        var previous = SyncState(device: Host.current().localizedName ?? "Mac")
        if FileManager.default.fileExists(atPath: own.path) {
            guard let data = try? Data(contentsOf: own), let state = try? Sync.state(from: data) else {
                fail("No se puede leer \(own.path)")
                return nil
            }
            ownData = data
            previous = state
        }
        var unreadable: [String] = []
        let others = Sync.otherDevices(in: names, own: device)
            .map { folder.appending(path: $0) }
            .filter(Self.isDownloaded)
            .compactMap { file -> SyncState? in
                do {
                    return try Sync.state(from: Data(contentsOf: file))
                } catch {
                    NSLog("Sincronización: %@ %@", file.path, "\(error)")
                    unreadable.append(file.path)
                    return nil
                }
            }

        var stamped = Sync.stamp(
            previous, current: current, defaults: Self.defaults, at: Date(),
            configModified: Self.modified(ConfigFile.url),
            themesModified: current.themes.keys.reduce(into: [:]) { dates, name in
                dates[name] = Self.modified(Self.themesFolder.appending(path: name))
            }
        )
        stamped.history = library.visits.entries
        stamped.historyCleared = [previous.historyCleared, library.historyCleared].compactMap { $0 }.max()
        let merged = Sync.merge(stamped, with: others)
        let received = Sync.snapshot(of: merged)

        do {
            if try applyFiles(received, over: current) {
                applying = true
                reloadConfig()
                applying = false
            }
        } catch {
            fail("No se puede escribir en \(ConfigFile.url.deletingLastPathComponent().path)")
            return nil
        }

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            let data = try encoder.encode(merged)
            if data != ownData { try data.write(to: own, options: .atomic) }
        } catch {
            fail("No se puede escribir en \(folder.path)")
            return nil
        }
        apply(merged, received: received, others: others, over: current)
        if unreadable.isEmpty {
            status = .synced(Date())
        } else {
            fail("No se puede leer \(unreadable.joined(separator: ", "))")
        }
        return received.extensions.filter { ChromeStore.identifier(in: $0) == $0 }
    }

    private static func modified(_ file: URL) -> Date? {
        try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    private static func isDownloaded(_ file: URL) -> Bool {
        let status = try? file.resourceValues(forKeys: [.ubiquitousItemDownloadingStatusKey]).ubiquitousItemDownloadingStatus
        guard let status, status != .current else { return true }
        try? FileManager.default.startDownloadingUbiquitousItem(at: file)
        return false
    }

    private static var deviceID: String? {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        defer { IOObjectRelease(service) }
        return IORegistryEntryCreateCFProperty(service, kIOPlatformUUIDKey as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? String
    }

    private static let defaults = SyncSnapshot(
        config: Config.template,
        themes: [:],
        bookmarks: [:],
        preferences: ["search.engine": SearchEngine.duckDuckGo.rawValue, "adblock.disabled": "false", "vimkeys.disabled": "false"],
        extensions: [],
        zoom: [:]
    )

    private struct Unreadable: Error {
        let path: String
    }

    private static func readable<Value>(_ url: URL, _ read: (URL) throws -> Value) throws(Unreadable) -> Value {
        do {
            return try read(url)
        } catch {
            throw Unreadable(path: url.path)
        }
    }

    private func currentSnapshot(installed: Set<String>) throws(Unreadable) -> SyncSnapshot {
        if let file = library.unreadable.first { throw Unreadable(path: file.path) }
        let themes = try Self.readable(Self.themesFolder) { try LocalFile.contents(of: $0, options: .skipsHiddenFiles) }
        var texts: [String: String] = [:]
        for file in themes where !file.hasDirectoryPath {
            texts[file.lastPathComponent] = try Self.readable(file, LocalFile.text)
        }
        let stored = UserDefaults.standard
        return SyncSnapshot(
            config: try Self.readable(ConfigFile.url, LocalFile.text) ?? Config.template,
            themes: texts,
            bookmarks: Dictionary(library.bookmarks.items.map { ($0.url.absoluteString, $0) }, uniquingKeysWith: { $1 }),
            preferences: [
                "search.engine": stored.string(forKey: "search.engine") ?? SearchEngine.duckDuckGo.rawValue,
                "adblock.disabled": stored.bool(forKey: "adblock.disabled") ? "true" : "false",
                "vimkeys.disabled": stored.bool(forKey: "vimkeys.disabled") ? "true" : "false",
            ],
            extensions: gap.present(installed: installed),
            zoom: library.zoom.factors
        )
    }

    private func applyFiles(_ received: SyncSnapshot, over current: SyncSnapshot) throws -> Bool {
        let themes = Set(received.themes.keys).union(current.themes.keys).filter { !$0.contains("/") && received.themes[$0] != current.themes[$0] }
        for name in themes {
            let file = Self.themesFolder.appending(path: name)
            if let text = received.themes[name] {
                try FileManager.default.createDirectory(at: Self.themesFolder, withIntermediateDirectories: true)
                try text.write(to: file, atomically: true, encoding: .utf8)
            } else {
                try FileManager.default.removeItem(at: file)
            }
        }
        if received.config != current.config {
            try FileManager.default.createDirectory(at: ConfigFile.url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try received.config.write(to: ConfigFile.url, atomically: true, encoding: .utf8)
        }
        return !themes.isEmpty || received.config != current.config
    }

    private func apply(_ merged: SyncState, received: SyncSnapshot, others: [SyncState], over current: SyncSnapshot) {
        let bookmarksChanged = received.bookmarks != current.bookmarks
        if bookmarksChanged {
            library.bookmarks = Bookmarks(items: Sync.bookmarks(merged.bookmarks, keepingOrderOf: library.bookmarks.items))
        }

        let zoomChanged = received.zoom != current.zoom
        if zoomChanged { library.zoom = SiteZoom(factors: received.zoom) }

        let preferences = Self.preferenceKeys.compactMap { key in
            received.preferences[key].flatMap { $0 == current.preferences[key] ? nil : (key, $0) }
        }
        for (key, value) in preferences {
            if key == "search.engine" {
                UserDefaults.standard.set(value, forKey: key)
            } else {
                UserDefaults.standard.set(value == "true", forKey: key)
            }
        }
        if !preferences.isEmpty { preferencesChanged() }

        let history = Sync.history(of: [merged] + others, cleared: merged.historyCleared)
        let visits = Sync.history(of: [merged], cleared: merged.historyCleared)
        let historyChanged = history.entries != History(entries: library.history.entries).entries
            || visits.entries != History(entries: library.visits.entries).entries
        if historyChanged {
            library.history = history
            library.visits = visits
        }

        applying = true
        if bookmarksChanged { library.saveBookmarks() }
        if zoomChanged { library.saveZoom() }
        if historyChanged { library.saveHistory() }
        applying = false
    }
}
