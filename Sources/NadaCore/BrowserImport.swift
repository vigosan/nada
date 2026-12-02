import Foundation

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
            return [Bookmark(url: url, title: node.name, category: category(path, fallback: browser))]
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
            let title = (node["URIDictionary"] as? [String: Any])?["title"] as? String ?? url.host() ?? url.absoluteString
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
