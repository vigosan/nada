import AppKit
import IOKit
import NadaCore
import WebKit

final class SyncModule: BrowserModule {
    private nonisolated static let themesFolder = URL.homeDirectory.appending(path: ".config/nada/themes")
    private static let preferenceKeys = ["search.engine", "adblock.disabled", "vimkeys.disabled"]

    private let library: Library
    private let extensions: ExtensionsModule
    private let reloadConfig: () -> Void
    private let preferencesChanged: () -> Void
    private let statusChanged: () -> Void
    private var status: SyncStatus {
        didSet { if status != oldValue { statusChanged() } }
    }
    private var running = false
    private var again = false
    private var retry = false
    private var applying = false
    private var changed = false
    private var seen: [String: Date]?
    private var pending: DispatchWorkItem?
    private let queue = DispatchQueue(label: "nada.sync")
    private var watcher: DispatchSourceFileSystemObject?
    private var activation: NSObjectProtocol?

    init(library: Library, extensions: ExtensionsModule, reloadConfig: @escaping () -> Void, preferencesChanged: @escaping () -> Void, statusChanged: @escaping () -> Void) {
        self.library = library
        self.extensions = extensions
        self.reloadConfig = reloadConfig
        self.preferencesChanged = preferencesChanged
        self.statusChanged = statusChanged
        status = Self.enabled ? .waiting : .off
        library.onChange = { [weak self] in self?.syncSoon() }
        extensions.onChange = { [weak self] in self?.syncSoon() }
        activation = NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in MainActor.assumeIsolated { self?.sync(retrying: true) } }
    }

    private static var enabled: Bool {
        UserDefaults.standard.bool(forKey: "sync.enabled")
    }

    private static var sharesHistory: Bool {
        UserDefaults.standard.bool(forKey: "sync.history")
    }

    private static var declined: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: "sync.extensions.declined") ?? []) }
        set { UserDefaults.standard.set(newValue.sorted(), forKey: "sync.extensions.declined") }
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
        [Setting(id: "sync", title: Strings.sync[appLanguage], value: status.label(now: Date(), appLanguage))] + (Self.enabled ? [
            Setting(id: "sync.history", title: Strings.syncHistory[appLanguage], value: Strings.syncHistoryValue(Self.sharesHistory)[appLanguage]),
        ] : [])
    }

    func configure(_ configuration: WKWebViewConfiguration) {}

    func run(_ commandID: String) {}

    func changeSetting(_ settingID: String) {
        if settingID == "sync.history" {
            UserDefaults.standard.set(!Self.sharesHistory, forKey: "sync.history")
            return sync()
        }
        UserDefaults.standard.set(!Self.enabled, forKey: "sync.enabled")
        if Self.enabled {
            status = .waiting
            sync()
        } else {
            status = .off
        }
    }

    func syncSoon() {
        guard !applying else { return }
        changed = true
        schedule()
    }

    func sync(retrying: Bool = false) {
        changed = true
        retry = retry || retrying
        run(blocking: false)
    }

    func syncBeforeQuitting() {
        changed = true
        run(blocking: true)
    }

    private func schedule() {
        guard pending == nil else { return }
        let work = DispatchWorkItem { [weak self] in self?.run(blocking: false) }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: work)
    }

    private func run(blocking: Bool) {
        pending?.cancel()
        pending = nil
        guard Self.enabled else {
            status = .off
            return
        }
        guard !running else {
            again = true
            return
        }
        guard let folder = prepareFolder() else { return }
        guard let device = Self.deviceID else { return fail(Strings.cannotIdentifyThisMac[appLanguage]) }
        running = true
        let local: (installed: Set<String>, current: SyncSnapshot)
        do {
            local = try localSnapshot()
        } catch {
            fail(Strings.cannotRead(error.path)[appLanguage])
            return finish()
        }
        let request = Request(
            folder: folder,
            device: device,
            current: local.current,
            visits: library.visits.entries,
            history: library.history.entries,
            cleared: library.historyCleared,
            sharesHistory: Self.sharesHistory,
            seen: changed ? nil : seen
        )
        changed = false
        background(blocking, { Self.exchange(request) }) { [self] outcome in
            receive(outcome, of: request, installed: local.installed, blocking: blocking)
        }
    }

    private func background<Value: Sendable>(_ blocking: Bool, _ work: @escaping @Sendable () -> Value, then: @escaping @MainActor @Sendable (Value) -> Void) {
        if blocking {
            then(queue.sync(execute: work))
        } else {
            queue.async {
                let value = work()
                DispatchQueue.main.async { then(value) }
            }
        }
    }

    private func receive(_ outcome: Outcome, of request: Request, installed: Set<String>, blocking: Bool) {
        let exchange: Exchange
        switch outcome {
        case .unchanged:
            return finish()
        case .waiting:
            status = .waiting
            return finish()
        case .failed(let message):
            fail(message)
            return finish()
        case .merged(let merged):
            exchange = merged
        }
        guard (try? localSnapshot())?.current == request.current else {
            changed = true
            schedule()
            return finish()
        }
        do {
            if try applyFiles(exchange.received, over: request.current) {
                applying = true
                reloadConfig()
                applying = false
            }
        } catch {
            fail(Strings.cannotWrite(to: ConfigFile.url.deletingLastPathComponent().path)[appLanguage])
            return finish()
        }
        apply(exchange, over: request)
        let own = request.folder.appending(path: "\(request.device).json")
        background(blocking, {
            Result { if exchange.data != exchange.ownData { try exchange.data.write(to: own, options: .atomic) } }
        }) { [self] written in
            guard case .success = written else {
                fail(Strings.cannotWrite(to: request.folder.path)[appLanguage])
                return finish()
            }
            seen = exchange.seen
            if exchange.unreadable.isEmpty {
                status = .synced(Date())
            } else {
                fail(Strings.cannotRead(exchange.unreadable.joined(separator: ", "))[appLanguage])
            }
            install(exchange.received.extensions.filter { ChromeStore.identifier(in: $0) == $0 }, installed: installed)
        }
    }

    private func install(_ wanted: Set<String>, installed: Set<String>) {
        Self.declined.formIntersection(wanted.subtracting(installed))
        let attempt = gap.attempt(wanted: wanted, installed: installed, retrying: retry, declined: Self.declined)
        retry = false
        gap = ExtensionGap(wanted: wanted, installed: installed)
        guard attempt != installed else { return report() }
        Task { @MainActor in
            Self.declined.formUnion(await extensions.sync(installed: attempt))
            if let after = try? extensions.installedStoreExtensions {
                gap = gap.remaining(installed: after)
            }
            report()
        }
    }

    private func report() {
        let failed = gap.missing.subtracting(Self.declined)
        if !failed.isEmpty {
            fail(Strings.couldNotInstall(failed.sorted().joined(separator: ", "))[appLanguage])
        }
        finish()
    }

    private func finish() {
        running = false
        if again {
            again = false
            run(blocking: false)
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
                fail(Strings.iCloudDriveIsOff[appLanguage])
                return nil
            }
            folder = drive.appending(path: "Nada")
        }
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            fail(Strings.cannotWrite(to: folder.path)[appLanguage])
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
        source.setEventHandler { [weak self] in self?.schedule() }
        source.setCancelHandler { close(descriptor) }
        source.resume()
        watcher = source
    }

    private nonisolated struct Request: Sendable {
        let folder: URL
        let device: String
        let current: SyncSnapshot
        let visits: [HistoryEntry]
        let history: [HistoryEntry]
        let cleared: Date?
        let sharesHistory: Bool
        let seen: [String: Date]?
    }

    private nonisolated struct Exchange: Sendable {
        let merged: SyncState
        let received: SyncSnapshot
        let data: Data
        let ownData: Data?
        let unreadable: [String]
        let seen: [String: Date]
        let history: (all: History, own: History)?
    }

    private nonisolated enum Outcome: Sendable {
        case unchanged, waiting, failed(String), merged(Exchange)
    }

    private nonisolated static func exchange(_ request: Request) -> Outcome {
        let folder = request.folder
        let own = folder.appending(path: "\(request.device).json")
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for name in names where name.hasPrefix(".") && name.hasSuffix(".json.icloud") {
            try? FileManager.default.startDownloadingUbiquitousItem(at: folder.appending(path: String(name.dropFirst().dropLast(7))))
        }
        guard !names.contains(".\(request.device).json.icloud"), isDownloaded(own) else { return .waiting }
        let files = Sync.otherDevices(in: names, own: request.device)
            .map { folder.appending(path: $0) }
            .filter(isDownloaded)
        let seen = Dictionary(uniqueKeysWithValues: files.map { ($0.lastPathComponent, modified($0) ?? .distantPast) })
        guard seen != request.seen else { return .unchanged }

        var ownData: Data?
        var previous = SyncState(device: Host.current().localizedName ?? "Mac")
        if FileManager.default.fileExists(atPath: own.path) {
            guard let data = try? Data(contentsOf: own), let state = try? Sync.state(from: data) else {
                return .failed(Strings.cannotRead(own.path)[appLanguage])
            }
            ownData = data
            previous = state
        }
        var unreadable: [String] = []
        let others = files.compactMap { file -> SyncState? in
            do {
                return try Sync.state(from: Data(contentsOf: file))
            } catch {
                NSLog("Sincronización: %@ %@", file.path, "\(error)")
                unreadable.append(file.path)
                return nil
            }
        }

        let current = request.current
        var stamped = Sync.stamp(
            previous, current: current, defaults: defaults, at: Date(),
            configModified: modified(ConfigFile.url),
            themesModified: current.themes.keys.reduce(into: [:]) { dates, name in
                dates[name] = modified(themesFolder.appending(path: name))
            }
        )
        stamped.record(request.visits, cleared: request.cleared, shared: request.sharesHistory)
        let merged = Sync.merge(stamped, with: others)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(merged) else { return .failed(Strings.cannotWrite(to: folder.path)[appLanguage]) }

        let history = Sync.history(of: [merged] + others, cleared: merged.historyCleared)
        let visits = Sync.history(of: [merged], cleared: merged.historyCleared)
        let historyChanged = request.sharesHistory && (history.entries != History(entries: request.history).entries
            || visits.entries != History(entries: request.visits).entries)

        return .merged(Exchange(
            merged: merged,
            received: Sync.snapshot(of: merged),
            data: data,
            ownData: ownData,
            unreadable: unreadable,
            seen: seen,
            history: historyChanged ? (history, visits) : nil
        ))
    }

    private nonisolated static func modified(_ file: URL) -> Date? {
        try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }

    private nonisolated static func isDownloaded(_ file: URL) -> Bool {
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

    private nonisolated static let defaults = SyncSnapshot(
        config: Config.template(appLanguage),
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

    private func localSnapshot() throws(Unreadable) -> (installed: Set<String>, current: SyncSnapshot) {
        let installed = try Self.readable(ExtensionsModule.folder) { _ in try extensions.installedStoreExtensions }
        return (installed, try currentSnapshot(installed: installed))
    }

    private func currentSnapshot(installed: Set<String>) throws(Unreadable) -> SyncSnapshot {
        if let file = library.unreadableSynced.first { throw Unreadable(path: file.path) }
        let themes = try Self.readable(Self.themesFolder) { try LocalFile.contents(of: $0, options: .skipsHiddenFiles) }
        var texts: [String: String] = [:]
        for file in themes where !file.hasDirectoryPath {
            texts[file.lastPathComponent] = try Self.readable(file, LocalFile.text)
        }
        let stored = UserDefaults.standard
        return SyncSnapshot(
            config: Config.shared(try Self.readable(ConfigFile.url, LocalFile.text) ?? Config.template(appLanguage)),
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
            let local = try LocalFile.text(at: ConfigFile.url) ?? ""
            try Config.receiving(received.config, over: local).write(to: ConfigFile.url, atomically: true, encoding: .utf8)
        }
        return !themes.isEmpty || received.config != current.config
    }

    private func apply(_ exchange: Exchange, over request: Request) {
        let merged = exchange.merged
        let received = exchange.received
        let current = request.current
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

        let history = exchange.history.flatMap { history in
            library.visits.entries == request.visits && library.historyCleared == request.cleared ? history : nil
        }
        if let history {
            library.history = history.all
            library.visits = history.own
        }
        let historyChanged = history != nil

        applying = true
        if bookmarksChanged { library.saveBookmarks() }
        if zoomChanged { library.saveZoom() }
        if historyChanged { library.saveHistory() }
        applying = false
    }
}
