import Foundation

public enum Language: String, CaseIterable, Sendable {
    case en
    case es

    public static func matching(_ preferred: [String]) -> Language {
        preferred.lazy
            .compactMap { Language(rawValue: String($0.prefix { $0 != "-" && $0 != "_" }).lowercased()) }
            .first ?? .en
    }
}

public struct Text: Equatable, Sendable {
    private let en: String
    private let es: String

    public init(en: String, es: String) {
        self.en = en
        self.es = es
    }

    public init(_ same: String) {
        self.init(en: same, es: same)
    }

    public subscript(_ language: Language) -> String {
        switch language {
        case .en: en
        case .es: es
        }
    }
}

public enum Strings {}
