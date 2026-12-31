import Foundation
import NadaCore

final class Library {
    private let historyFile: URL
    private let visitsFile: URL
    private let bookmarksFile: URL
    var history: History
    var visits: History
    var historyCleared: Date?
    var onChange: () -> Void = {}
    var bookmarks: Bookmarks
    private let zoomFile: URL
    var zoom: SiteZoom
    private let permissionsFile: URL
    var permissions: SitePermissions
    let unreadable: [URL]

    var unreadableSynced: [URL] {
        unreadable.filter { $0 != permissionsFile }
    }
    private let saveDelay: TimeInterval
    private var historySave: DispatchWorkItem?

    init(folder: URL = .applicationSupportDirectory.appending(path: "Nada"), saveDelay: TimeInterval = 2) {
        self.saveDelay = saveDelay
        historyFile = folder.appending(path: "history.json")
        visitsFile = folder.appending(path: "visits.json")
        bookmarksFile = folder.appending(path: "bookmarks.json")
        zoomFile = folder.appending(path: "zoom.json")
        permissionsFile = folder.appending(path: "permissions.json")
        var unreadable: [URL] = []
        func load<Value: Decodable>(_ type: Value.Type, from file: URL) -> Value? {
            do {
                return try LocalFile.decode(type, at: file)
            } catch {
                NSLog("No se pudo leer %@: %@", file.path, "\(error)")
                unreadable.append(file)
                return nil
            }
        }
        history = load(History.self, from: historyFile) ?? History()
        visits = load(History.self, from: visitsFile) ?? history
        bookmarks = load(Bookmarks.self, from: bookmarksFile) ?? Bookmarks()
        zoom = load(SiteZoom.self, from: zoomFile) ?? SiteZoom()
        permissions = load(SitePermissions.self, from: permissionsFile) ?? SitePermissions()
        self.unreadable = unreadable
    }

    nonisolated static func save(_ value: some Encodable, to file: URL) {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(value).write(to: file, options: .atomic)
        } catch {
            NSLog("No se pudo guardar %@: %@", file.lastPathComponent, "\(error)")
        }
    }

    private nonisolated static func save(_ value: some Encodable, to file: URL, unless unreadable: [URL]) {
        guard !unreadable.contains(file) else {
            return NSLog("No se guarda %@ para no borrar lo que no se pudo leer", file.path)
        }
        save(value, to: file)
    }

    func recordVisit(url: URL, title: String, at date: Date, newVisit: Bool) {
        history.record(url: url, title: title, at: date, newVisit: newVisit)
        visits.record(url: url, title: title, at: date, newVisit: newVisit)
        if newVisit { saveHistorySoon() }
    }

    func clearHistory(at date: Date) {
        history.clear()
        visits.clear()
        historyCleared = date
        saveHistory()
    }

    func saveHistory() {
        historySave?.cancel()
        historySave = nil
        Self.save(history, to: historyFile, unless: unreadable)
        Self.save(visits, to: visitsFile, unless: unreadable)
        onChange()
    }

    func saveHistorySoon() {
        onChange()
        guard historySave == nil else { return }
        let work = DispatchWorkItem { [weak self, historyFile, visitsFile] in
            self?.historySave = nil
            guard let history = self?.history, let visits = self?.visits, let unreadable = self?.unreadable else { return }
            DispatchQueue.global(qos: .utility).async {
                Self.save(history, to: historyFile, unless: unreadable)
                Self.save(visits, to: visitsFile, unless: unreadable)
            }
        }
        historySave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + saveDelay, execute: work)
    }

    func saveZoom() {
        Self.save(zoom, to: zoomFile, unless: unreadable)
        onChange()
    }

    func savePermissions() {
        Self.save(permissions, to: permissionsFile, unless: unreadable)
    }

    func saveBookmarks() {
        Self.save(bookmarks, to: bookmarksFile, unless: unreadable)
        onChange()
    }
}
