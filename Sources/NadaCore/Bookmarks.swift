import Foundation

public struct Bookmark: Codable, Equatable, Sendable {
    public var url: URL
    public var title: String
    public var category: String
}

public struct Bookmarks: Codable, Sendable {
    public static let uncategorized = "Sin categoría"

    public static func displayName(of category: String, _ language: Language) -> String {
        category == uncategorized ? Strings.uncategorized[language] : category
    }

    public private(set) var items: [Bookmark] = []

    public init() {}

    public init(items: [Bookmark]) {
        self.items = items
    }

    public var categories: [String] {
        Set(items.map(\.category)).sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    public func bookmark(for url: URL) -> Bookmark? {
        items.first { $0.url == url }
    }

    public func items(in category: String) -> [Bookmark] {
        items.filter { $0.category == category }
    }

    public func matches(for query: String) -> [Bookmark] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return [] }
        return items.filter { bookmark in
            [bookmark.title, bookmark.url.absoluteString, bookmark.category].contains {
                $0.range(of: text, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
    }

    public mutating func save(url: URL, title: String, category: String) {
        let bookmark = Bookmark(url: url, title: title, category: category)
        if let index = items.firstIndex(where: { $0.url == url }) {
            items[index] = bookmark
        } else {
            items.append(bookmark)
        }
    }

    @discardableResult
    public mutating func absorb(_ imported: [Bookmark]) -> Int {
        var known = Set(items.map(\.url))
        let added = imported.filter { known.insert($0.url).inserted }
        items += added
        return added.count
    }

    public mutating func rename(category: String, to name: String) {
        for index in items.indices where items[index].category == category {
            items[index].category = name
        }
    }

    public mutating func remove(url: URL) {
        items.removeAll { $0.url == url }
    }
}
