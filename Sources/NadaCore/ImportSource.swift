import Foundation

public enum ImportSource: String, CaseIterable, Sendable {
    case chrome
    case brave
    case edge
    case arc
    case safari

    public var name: String {
        switch self {
        case .chrome: "Chrome"
        case .brave: "Brave"
        case .edge: "Edge"
        case .arc: "Arc"
        case .safari: "Safari"
        }
    }

    public func bookmarks(home: URL) -> URL {
        self == .safari ? home.appending(path: "Library/Safari/Bookmarks.plist") : profile(home).appending(path: "Bookmarks")
    }

    public func history(home: URL) -> URL {
        self == .safari ? home.appending(path: "Library/Safari/History.db") : profile(home).appending(path: "History")
    }

    public static func available(home: URL, fileExists: (URL) -> Bool) -> [ImportSource] {
        allCases.filter { $0 == .safari || fileExists($0.bookmarks(home: home)) || fileExists($0.history(home: home)) }
    }

    private func profile(_ home: URL) -> URL {
        let folder = switch self {
        case .chrome: "Google/Chrome"
        case .brave: "BraveSoftware/Brave-Browser"
        case .edge: "Microsoft Edge"
        case .arc: "Arc/User Data"
        case .safari: "Safari"
        }
        return home.appending(path: "Library/Application Support").appending(path: folder).appending(path: "Default")
    }
}
