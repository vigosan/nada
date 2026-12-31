import Foundation

public struct HistoryEntry: Codable, Equatable, Sendable {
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

private struct SearchKey: Sendable {
    let site: String
    let isSiteRoot: Bool
    let isResultsPage: Bool
    let text: [UInt8]

    init(_ entry: HistoryEntry) {
        site = entry.site
        isSiteRoot = entry.isSiteRoot
        isResultsPage = SearchEngine.isResultsPage(entry.url)
        text = Self.fold("\(entry.url.absoluteString)\n\(entry.title)")
    }

    static func fold(_ text: String) -> [UInt8] {
        Array(text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).utf8)
    }

    func contains(_ folded: [UInt8]) -> Bool {
        memmem(text, text.count, folded, folded.count) != nil
    }
}

public struct History: Codable, Sendable {
    private enum CodingKeys: CodingKey {
        case entries, capacity
    }

    public private(set) var entries: [HistoryEntry] = []
    private var keys: [SearchKey] = []
    private var capacity: Int

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        entries = try values.decode([HistoryEntry].self, forKey: .entries)
        capacity = try values.decode(Int.self, forKey: .capacity)
        keys = entries.map(SearchKey.init)
    }

    public init(capacity: Int = 5000) {
        self.capacity = capacity
    }

    public init(entries: [HistoryEntry], capacity: Int = 5000) {
        self.capacity = capacity
        self.entries = Array(entries.sorted { $0.lastVisit > $1.lastVisit }.prefix(capacity))
        keys = self.entries.map(SearchKey.init)
    }

    public mutating func record(url: URL, title: String, at date: Date, newVisit: Bool) {
        guard !SearchEngine.isResultsPage(url) else { return }
        if let index = entries.firstIndex(where: { $0.url == url }) {
            if entries[index].title != title {
                entries[index].title = title
                keys[index] = SearchKey(entries[index])
            }
            entries[index].lastVisit = date
            entries[index].visits += newVisit ? 1 : 0
            return
        }
        let entry = HistoryEntry(url: url, title: title, visits: 1, lastVisit: date)
        entries.append(entry)
        keys.append(SearchKey(entry))
        if entries.count > capacity, let oldest = entries.indices.min(by: { entries[$0].lastVisit < entries[$1].lastVisit }) {
            entries.remove(at: oldest)
            keys.remove(at: oldest)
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
        keys = []
    }

    public func matches(for query: String) -> (strong: [HistoryEntry], weak: [HistoryEntry]) {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !text.isEmpty else { return ([], []) }
        let folded = SearchKey.fold(text)
        var hosts: [Int] = []
        var mentions: [Int] = []
        for (index, key) in keys.enumerated() where !key.isResultsPage {
            if key.site.hasPrefix(text) {
                hosts.append(index)
            } else if key.contains(folded) {
                mentions.append(index)
            }
        }
        let better: (Int, Int) -> Bool = { [entries] in
            (entries[$0].visits, entries[$0].lastVisit) > (entries[$1].visits, entries[$1].lastVisit)
        }
        hosts.sort(by: better)
        mentions.sort(by: better)
        var proposed: Set<String> = []
        let strong = (hosts.filter { keys[$0].isSiteRoot } + hosts.filter { !keys[$0].isSiteRoot })
            .filter { proposed.insert(keys[$0].site).inserted }
        return (strong.prefix(3).map { entries[$0] }, mentions.prefix(5).map { entries[$0] })
    }
}
