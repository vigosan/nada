import Foundation

public struct SiteExceptions: Equatable {
    public private(set) var sites: [String]

    public init(sites: [String]) {
        self.sites = sites
    }

    public static func site(of url: URL?) -> String? {
        guard let url, ["http", "https"].contains(url.scheme?.lowercased()), let host = url.host()?.lowercased() else { return nil }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    public func contains(_ url: URL?) -> Bool {
        Self.site(of: url).map(sites.contains) ?? false
    }

    public mutating func toggle(_ site: String) {
        if let index = sites.firstIndex(of: site) {
            sites.remove(at: index)
        } else {
            sites.append(site)
        }
    }

    static func matchesPage(_ sites: [String]) -> String {
        let list = (try? JSONEncoder().encode(sites)).map { String(decoding: $0, as: UTF8.self) } ?? "[]"
        return #"\#(list).includes(location.hostname.replace(/^www\./, ""))"#
    }

    public func skipping(_ script: String) -> String {
        sites.isEmpty ? script : "if (!\(Self.matchesPage(sites))) {\n\(script)\n}"
    }
}
