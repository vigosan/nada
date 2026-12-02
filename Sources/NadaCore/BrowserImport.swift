import Foundation
import SQLite3

public enum BrowserImport {
    public static func chromiumBookmarks(_ json: Data, browser: String) throws -> [Bookmark] {
        let file = try JSONDecoder().decode(ChromiumFile.self, from: json)
        return [file.roots.bookmark_bar, file.roots.other, file.roots.synced].compactMap { $0 }.flatMap {
            chromium($0.children ?? [], path: [], browser: browser)
        }
    }

    public static func safariBookmarks(_ plist: Data, readingList: String) throws -> [Bookmark] {
        guard let root = try PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any] else { return [] }
        return children(of: root).flatMap { node -> [Bookmark] in
            guard node["WebBookmarkType"] as? String == "WebBookmarkTypeList" else { return safari(node, path: [], fallback: "Safari") }
            let title = node["Title"] as? String ?? ""
            if title == "com.apple.ReadingList" { return children(of: node).flatMap { safari($0, path: [], fallback: readingList) } }
            let path = ["BookmarksBar", "BookmarksMenu"].contains(title) ? [] : [title]
            return children(of: node).flatMap { safari($0, path: path, fallback: "Safari") }
        }
    }

    public struct UnreadableDatabase: Error {
        public let path: String
        public let denied: Bool

        public init(path: String, denied: Bool) {
            self.path = path
            self.denied = denied
        }
    }

    public static func isPermissionDenied(_ error: Error) -> Bool {
        if let database = error as? UnreadableDatabase { return database.denied }
        if let cocoa = error as? CocoaError { return cocoa.code == .fileReadNoPermission }
        let error = error as NSError
        return error.domain == NSPOSIXErrorDomain && [Int(EPERM), Int(EACCES)].contains(error.code)
    }

    public static func seen(_ entries: [HistoryEntry], at date: Date) -> [HistoryEntry] {
        entries.map { HistoryEntry(url: $0.url, title: $0.title, visits: $0.visits, lastVisit: max($0.lastVisit, date)) }
    }

    public static let historyLimit = 5000

    public static func chromiumHistory(at file: URL) throws -> [HistoryEntry] {
        try rows(
            in: file,
            "SELECT url, title, visit_count, last_visit_time FROM urls WHERE hidden = 0 ORDER BY last_visit_time DESC LIMIT \(historyLimit)"
        ) { Date(timeIntervalSince1970: $0 / 1_000_000 - 11_644_473_600) }
    }

    public static func safariHistory(at file: URL) throws -> [HistoryEntry] {
        try rows(
            in: file,
            """
            SELECT i.url, v.title, i.visit_count, MAX(v.visit_time) FROM history_items i
            JOIN history_visits v ON v.history_item = i.id GROUP BY i.id ORDER BY 4 DESC LIMIT \(historyLimit)
            """
        ) { Date(timeIntervalSinceReferenceDate: $0) }
    }

    private static func rows(in file: URL, _ query: String, date: (Double) -> Date) throws -> [HistoryEntry] {
        var components = URLComponents(url: file, resolvingAgainstBaseURL: false)
        components?.scheme = "file"
        components?.queryItems = [URLQueryItem(name: "immutable", value: "1")]
        var handle: OpaquePointer?
        defer { sqlite3_close(handle) }
        guard let address = components?.string else { throw UnreadableDatabase(path: file.path, denied: false) }
        let opened = sqlite3_open_v2(address, &handle, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil)
        guard opened == SQLITE_OK else {
            throw UnreadableDatabase(path: file.path, denied: [EPERM, EACCES].contains(sqlite3_system_errno(handle)) || opened == SQLITE_PERM)
        }
        var statement: OpaquePointer?
        defer { sqlite3_finalize(statement) }
        guard sqlite3_prepare_v2(handle, query, -1, &statement, nil) == SQLITE_OK else {
            throw UnreadableDatabase(path: file.path, denied: [EPERM, EACCES].contains(sqlite3_system_errno(handle)))
        }
        var entries: [HistoryEntry] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let text = sqlite3_column_text(statement, 0), let url = webAddress(String(cString: text)) else { continue }
            let title = sqlite3_column_text(statement, 1).map { String(cString: $0) } ?? ""
            entries.append(HistoryEntry(
                url: url,
                title: title.isEmpty ? url.host() ?? url.absoluteString : title,
                visits: max(1, Int(sqlite3_column_int64(statement, 2))),
                lastVisit: date(sqlite3_column_double(statement, 3))
            ))
        }
        return entries
    }

    static func webAddress(_ text: String?) -> URL? {
        guard let text, let url = URL(string: text), ["http", "https"].contains(url.scheme?.lowercased()), url.host() != nil else { return nil }
        return url
    }

    private static func category(_ path: [String], fallback: String) -> String {
        path.isEmpty ? fallback : path.joined(separator: " › ")
    }

    private static func chromium(_ nodes: [ChromiumNode], path: [String], browser: String) -> [Bookmark] {
        nodes.flatMap { node -> [Bookmark] in
            if node.type == "folder" { return chromium(node.children ?? [], path: path + [node.name], browser: browser) }
            guard let url = webAddress(node.url) else { return [] }
            return [Bookmark(url: url, title: node.name.isEmpty ? url.host() ?? url.absoluteString : node.name, category: category(path, fallback: browser))]
        }
    }

    private static func children(of node: [String: Any]) -> [[String: Any]] {
        node["Children"] as? [[String: Any]] ?? []
    }

    private static func safari(_ node: [String: Any], path: [String], fallback: String) -> [Bookmark] {
        switch node["WebBookmarkType"] as? String {
        case "WebBookmarkTypeList":
            return children(of: node).flatMap { safari($0, path: path + [node["Title"] as? String ?? ""], fallback: fallback) }
        case "WebBookmarkTypeLeaf":
            guard let url = webAddress(node["URLString"] as? String) else { return [] }
            let named = (node["URIDictionary"] as? [String: Any])?["title"] as? String ?? ""
            let title = named.isEmpty ? url.host() ?? url.absoluteString : named
            return [Bookmark(url: url, title: title, category: category(path, fallback: fallback))]
        default:
            return []
        }
    }

    private struct ChromiumFile: Decodable {
        struct Roots: Decodable {
            let bookmark_bar: ChromiumNode?
            let other: ChromiumNode?
            let synced: ChromiumNode?
        }

        let roots: Roots
    }

    private struct ChromiumNode: Decodable {
        let type: String
        let name: String
        let url: String?
        let children: [ChromiumNode]?
    }
}
