import Foundation

public struct RemoteUsage: Error {
    public func text(_ language: Language) -> String {
        Strings.remoteUsage[language]
    }

    public init() {}
}

public enum RemoteRequest: Codable, Equatable, Sendable {
    case open(String)
    case tabs(json: Bool)
    case eval(String)
    case text
    case markdown(tab: Int?)
    case screenshot(String)

    public static func isCommand(_ word: String) -> Bool {
        !word.hasPrefix("-")
    }

    public init(arguments: [String], folder: String) throws {
        let rest = Array(arguments.dropFirst())
        switch (arguments.first, rest.isEmpty) {
        case ("open", false): self = .open(rest.joined(separator: " "))
        case ("tabs", _): self = .tabs(json: rest.contains("--json"))
        case ("eval", false): self = .eval(rest.joined(separator: " "))
        case ("text", _): self = .text
        case ("markdown", true): self = .markdown(tab: nil)
        case ("markdown", false):
            guard let tab = Int(rest[0]) else { throw RemoteUsage() }
            self = .markdown(tab: tab)
        case ("screenshot", _):
            self = .screenshot(URL(fileURLWithPath: rest.first ?? "nada.png", relativeTo: URL(fileURLWithPath: folder, isDirectory: true)).standardizedFileURL.path)
        default: throw RemoteUsage()
        }
    }

    public init(line: some Collection<UInt8>) throws {
        self = try JSONDecoder().decode(Self.self, from: Data(line))
    }

    public func line() throws -> Data {
        try JSONEncoder().encode(self) + Data("\n".utf8)
    }
}

public enum RemoteAccess: String, Sendable {
    case off = "false"
    case read
    case full = "true"

    public static func needed(for request: RemoteRequest) -> RemoteAccess {
        switch request {
        case .tabs, .text, .markdown: .read
        case .open, .eval, .screenshot: .full
        }
    }

    public func allows(_ request: RemoteRequest) -> Bool {
        self == .full || self == Self.needed(for: request)
    }
}

public struct RemoteResponse: Codable, Equatable, Sendable {
    public var ok: Bool
    public var output: String

    public init(ok: Bool, output: String) {
        self.ok = ok
        self.output = output
    }

    public init(line: some Collection<UInt8>) throws {
        self = try JSONDecoder().decode(Self.self, from: Data(line))
    }

    public func line() throws -> Data {
        try JSONEncoder().encode(self) + Data("\n".utf8)
    }
}

public struct RemoteTab: Codable, Equatable, Sendable {
    public var index: Int
    public var title: String
    public var url: String
    public var active: Bool

    public init(index: Int, title: String, url: String, active: Bool) {
        self.index = index
        self.title = title
        self.url = url
        self.active = active
    }

    public static func render(_ tabs: [RemoteTab], json: Bool) -> String {
        if json {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            return (try? encoder.encode(tabs)).map { String(decoding: $0, as: UTF8.self) } ?? "[]"
        }
        return tabs.map { tab in
            let title = tab.title.replacing(#/\s/#, with: " ")
            return "\(tab.index)\t\(tab.active ? "*" : " ")\t\(title)\t\(tab.url)"
        }.joined(separator: "\n")
    }
}

public enum RemoteResult {
    public static func render(_ value: Any?) -> String {
        switch value {
        case nil, is NSNull:
            return ""
        case let text as String:
            return text
        case let number as NSNumber:
            return CFGetTypeID(number) == CFBooleanGetTypeID() ? (number.boolValue ? "true" : "false") : number.stringValue
        case let value?:
            guard JSONSerialization.isValidJSONObject(value),
                  let data = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .withoutEscapingSlashes])
            else { return "\(value)" }
            return String(decoding: data, as: UTF8.self)
        }
    }
}
