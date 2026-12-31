import Foundation

public enum ErrorPage {
    public static func html(url: URL, reason: String, language: Language, colors: ThemeColors) -> String {
        let heading = escape(Strings.cannotOpen(url.host() ?? url.absoluteString)[language])
        return """
        <!doctype html>
        <html lang="\(language.rawValue)">
        <meta charset="utf-8">
        <meta name="color-scheme" content="\(colors.isDark ? "dark" : "light")">
        <title>\(heading)</title>
        <style>
          body { margin: 0; min-height: 100vh; display: grid; place-items: center; background: \(colors.background.hex); color: \(colors.dim.hex); font: 15px/1.6 -apple-system, sans-serif; }
          main { max-width: 32rem; padding: 2rem; }
          h1 { margin: 0 0 .5rem; color: \(colors.foreground.hex); font-size: 1.4rem; }
          p { margin: 0 0 1.25rem; }
          a { color: \(colors.accent.hex); }
        </style>
        <main>
          <h1>\(heading)</h1>
          <p>\(escape(reason))</p>
          <a href="\(escape(url.absoluteString))">\(Strings.retry[language])</a>
        </main>
        """
    }

    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}

public enum ForbiddenPort {
    private static let ports: Set<Int> = [
        0, 1, 7, 9, 11, 13, 15, 17, 19, 20, 21, 22, 23, 25, 37, 42, 43, 53, 69, 77, 79, 87, 95, 101, 102, 103, 104, 109, 110, 111,
        113, 115, 117, 119, 123, 135, 137, 139, 143, 161, 179, 389, 427, 465, 512, 513, 514, 515, 526, 530, 531, 532, 540, 548,
        554, 556, 563, 587, 601, 636, 989, 990, 993, 995, 1719, 1720, 1723, 2049, 3659, 4045, 4190, 5060, 5061, 6000, 6566,
        6665, 6666, 6667, 6668, 6669, 6679, 6697, 10080,
    ]

    public static func stops(_ url: URL) -> Bool {
        ["http", "https"].contains(url.scheme?.lowercased()) && url.port.map(ports.contains) ?? false
    }
}

public enum LinkClick {
    public static func opensNewTab(command: Bool, button: Int) -> Bool {
        command || button == 2
    }
}

public enum OutsideLink {
    private static let ownSchemes: Set<String> = [
        "http", "https", "about", "data", "blob", "file", "javascript", "webkit-extension", "applewebdata",
    ]

    public static func leavesBrowser(_ url: URL?) -> Bool {
        url?.scheme.map { !ownSchemes.contains($0.lowercased()) } ?? false
    }

    public static func asks(_ url: URL, byPerson: Bool) -> Bool {
        !byPerson || url.scheme?.lowercased() != "mailto"
    }
}

public enum ExtensionPage {
    public static func needsNormalPane(from page: URL?, to target: URL?) -> Bool {
        page?.scheme == "webkit-extension" && ["http", "https"].contains(target?.scheme)
    }
}

public struct TrustedCertificates {
    private struct Entry: Hashable {
        let certificate: Data
        let host: String
        let port: Int
    }

    private var entries: Set<Entry> = []

    public init() {}

    public func trusts(_ certificate: Data, host: String, port: Int) -> Bool {
        entries.contains(Entry(certificate: certificate, host: host, port: port))
    }

    public mutating func trust(_ certificate: Data, host: String, port: Int) {
        entries.insert(Entry(certificate: certificate, host: host, port: port))
    }
}

public enum Challenge: Equatable {
    case credentials
    case trust
    case system

    public init(method: String) {
        switch method {
        case NSURLAuthenticationMethodHTTPBasic, NSURLAuthenticationMethodHTTPDigest, NSURLAuthenticationMethodNTLM:
            self = .credentials
        case NSURLAuthenticationMethodServerTrust:
            self = .trust
        default:
            self = .system
        }
    }
}

public enum Downloads {
    public static func freeName(for suggested: String, exists: (String) -> Bool) -> String {
        let last = (suggested as NSString).lastPathComponent
        let name = ["", ".", "..", "/"].contains(last) ? "descarga" : last
        guard exists(name) else { return name }
        let base = (name as NSString).deletingPathExtension
        let suffix = (name as NSString).pathExtension.isEmpty ? "" : "." + (name as NSString).pathExtension
        var number = 2
        while exists("\(base) \(number)\(suffix)") { number += 1 }
        return "\(base) \(number)\(suffix)"
    }
}

public struct SessionSplit: Codable {
    public let layout: PaneLayout
    public let others: [Int: SessionPage]

    public init(layout: PaneLayout, others: [Int: SessionPage]) {
        self.layout = layout
        self.others = others
    }
}

public struct SessionPage: Codable, Equatable {
    public let url: URL
    public let title: String
    public let state: Data?
    public let split: SessionSplit?

    public init(url: URL, title: String, state: Data? = nil, split: SessionSplit? = nil) {
        self.url = url
        self.title = title
        self.state = state
        self.split = split
    }

    public init?(layout: PaneLayout, pages: [Int: SessionPage]) {
        guard let kept = layout.keeping(Set(pages.keys)), let page = pages[kept.focused] else { return nil }
        let others = pages.filter { $0.key != kept.focused }
        let split = others.isEmpty ? nil : SessionSplit(layout: kept, others: others)
        self.init(url: page.url, title: page.title, state: page.state, split: split)
    }

    public static func == (left: SessionPage, right: SessionPage) -> Bool {
        left.url == right.url && left.title == right.title && left.state == right.state
            && left.split?.others == right.split?.others && left.split?.layout.frames == right.split?.layout.frames
    }
}

public struct Session: Codable {
    public let tabs: [SessionPage]
    public let active: Int
    public let closed: [URL]
    private var others: [Session] = []

    public var windows: [Session] {
        [self] + others
    }

    public init(pages: [SessionPage?], active: Int, closed: [URL] = []) {
        tabs = pages.compactMap { $0 }
        self.active = max(0, min(tabs.count - 1, pages.prefix(active).compactMap { $0 }.count))
        self.closed = Array(closed.suffix(20))
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        tabs = try container.decode([SessionPage].self, forKey: .tabs)
        active = try container.decode(Int.self, forKey: .active)
        closed = try container.decodeIfPresent([URL].self, forKey: .closed) ?? []
        others = try container.decodeIfPresent([Session].self, forKey: .others) ?? []
    }

    public init?(windows: [Session]) {
        guard var first = windows.first(where: { !$0.tabs.isEmpty }) ?? windows.first else { return nil }
        first.others = Array(windows.filter { !$0.tabs.isEmpty }.dropFirst())
        self = first
    }
}

public enum TabLabel {
    public static func text(title: String, address: URL?, active: Bool, playing: Bool = false, waiting: Bool = false) -> String {
        (waiting && !active ? "● " : "") + (playing ? "♪ " : "") + text(title: title, address: address, active: active)
    }

    private static func text(title: String, address: URL?, active: Bool) -> String {
        guard active, let address, let scheme = address.scheme, ["http", "https"].contains(scheme),
              let host = address.host(percentEncoded: false) else { return title }
        let bare = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        let site = scheme == "http" ? "http://\(bare)" : bare
        return title == host || title == bare ? site : "\(site) — \(title)"
    }
}
