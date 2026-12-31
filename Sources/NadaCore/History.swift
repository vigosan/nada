import Foundation

public struct HistoryEntry: Codable, Equatable {
    public var url: URL
    public var title: String
    public var visits: Int
    public var lastVisit: Date

    var site: String {
        let host = url.host()?.lowercased() ?? ""
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    var isSiteRoot: Bool {
        ["", "/"].contains(url.path()) && url.query() == nil
    }

    func completes(_ typed: URL) -> Bool {
        let host = typed.host()?.lowercased() ?? ""
        let rest = site.dropFirst(host.count)
        return rest.isEmpty ? isSiteRoot : rest.first != "."
    }
}

public struct History: Codable {
    public private(set) var entries: [HistoryEntry] = []
    private var capacity: Int

    public init(capacity: Int = 5000) {
        self.capacity = capacity
    }

    public init(entries: [HistoryEntry], capacity: Int = 5000) {
        self.capacity = capacity
        self.entries = Array(entries.sorted { $0.lastVisit > $1.lastVisit }.prefix(capacity))
    }

    public mutating func record(url: URL, title: String, at date: Date, newVisit: Bool) {
        guard !SearchEngine.isResultsPage(url) else { return }
        if let index = entries.firstIndex(where: { $0.url == url }) {
            entries[index].title = title
            entries[index].lastVisit = date
            entries[index].visits += newVisit ? 1 : 0
            return
        }
        entries.append(HistoryEntry(url: url, title: title, visits: 1, lastVisit: date))
        if entries.count > capacity, let oldest = entries.indices.min(by: { entries[$0].lastVisit < entries[$1].lastVisit }) {
            entries.remove(at: oldest)
        }
    }

    @discardableResult
    public mutating func absorb(_ imported: [HistoryEntry]) -> Int {
        let before = Set(entries.map(\.url))
        var merged = Dictionary(entries.map { ($0.url, $0) }, uniquingKeysWith: { first, _ in first })
        for entry in imported where !SearchEngine.isResultsPage(entry.url) {
            guard let known = merged[entry.url] else {
                merged[entry.url] = entry
                continue
            }
            merged[entry.url] = HistoryEntry(
                url: entry.url,
                title: known.lastVisit >= entry.lastVisit ? known.title : entry.title,
                visits: max(known.visits, entry.visits),
                lastVisit: max(known.lastVisit, entry.lastVisit)
            )
        }
        self = History(entries: Array(merged.values), capacity: capacity)
        return Set(entries.map(\.url)).subtracting(before).count
    }

    public mutating func clear() {
        entries = []
    }

    public func matches(for query: String) -> (strong: [HistoryEntry], weak: [HistoryEntry]) {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !text.isEmpty else { return ([], []) }
        let ranked = entries
            .filter { !SearchEngine.isResultsPage($0.url) }
            .sorted { ($0.visits, $0.lastVisit) > ($1.visits, $1.lastVisit) }
        let matchingHost = ranked.filter { $0.site.hasPrefix(text) }
        var proposed: Set<String> = []
        let strong = (matchingHost.filter(\.isSiteRoot) + matchingHost.filter { !$0.isSiteRoot })
            .filter { proposed.insert($0.site).inserted }
        let weak = ranked.filter { entry in
            !entry.site.hasPrefix(text) && [entry.url.absoluteString, entry.title].contains {
                $0.range(of: text, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
        }
        return (Array(strong.prefix(3)), Array(weak.prefix(5)))
    }
}
