import Foundation
import NadaCore

final class Library {
    private static let historyFile = URL.applicationSupportDirectory.appending(path: "Nada/history.json")
    private static let visitsFile = URL.applicationSupportDirectory.appending(path: "Nada/visits.json")
    private static let bookmarksFile = URL.applicationSupportDirectory.appending(path: "Nada/bookmarks.json")
    var history: History
    var visits: History
    var historyCleared: Date?
    var onChange: () -> Void = {}
    var bookmarks: Bookmarks
    private static let zoomFile = URL.applicationSupportDirectory.appending(path: "Nada/zoom.json")
    var zoom: SiteZoom
    private static let permissionsFile = URL.applicationSupportDirectory.appending(path: "Nada/permissions.json")
    var permissions: SitePermissions
    let unreadable: [URL]

    var unreadableSynced: [URL] {
        unreadable.filter { $0 != Self.permissionsFile }
    }
    private var historySave: DispatchWorkItem?

    init() {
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
        history = load(History.self, from: Self.historyFile) ?? History()
        visits = load(History.self, from: Self.visitsFile) ?? history
        bookmarks = load(Bookmarks.self, from: Self.bookmarksFile) ?? Bookmarks()
        zoom = load(SiteZoom.self, from: Self.zoomFile) ?? SiteZoom()
        permissions = load(SitePermissions.self, from: Self.permissionsFile) ?? SitePermissions()
        self.unreadable = unreadable
    }

    static func save(_ value: some Encodable, to file: URL) {
        do {
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(value).write(to: file, options: .atomic)
        } catch {
            NSLog("No se pudo guardar %@: %@", file.lastPathComponent, "\(error)")
        }
    }

    private static func save(_ value: some Encodable, to file: URL, unless unreadable: [URL]) {
        guard !unreadable.contains(file) else {
            return NSLog("No se guarda %@ para no borrar lo que no se pudo leer", file.path)
        }
        save(value, to: file)
    }

    func recordVisit(url: URL, title: String, at date: Date, newVisit: Bool) {
        history.record(url: url, title: title, at: date, newVisit: newVisit)
        visits.record(url: url, title: title, at: date, newVisit: newVisit)
        saveHistorySoon()
    }

    func clearHistory(at date: Date) {
        history.clear()
        visits.clear()
        historyCleared = date
        saveHistory()
    }

    func saveHistory() {
        historySave?.cancel()
        Self.save(history, to: Self.historyFile, unless: unreadable)
        Self.save(visits, to: Self.visitsFile, unless: unreadable)
        onChange()
    }

    func saveHistorySoon() {
        historySave?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let history = self?.history, let visits = self?.visits, let unreadable = self?.unreadable else { return }
            DispatchQueue.global(qos: .utility).async {
                Self.save(history, to: Self.historyFile, unless: unreadable)
                Self.save(visits, to: Self.visitsFile, unless: unreadable)
            }
        }
        historySave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: work)
        onChange()
    }

    func saveZoom() {
        Self.save(zoom, to: Self.zoomFile, unless: unreadable)
        onChange()
    }

    func savePermissions() {
        Self.save(permissions, to: Self.permissionsFile, unless: unreadable)
    }

    func saveBookmarks() {
        Self.save(bookmarks, to: Self.bookmarksFile, unless: unreadable)
        onChange()
    }
}
