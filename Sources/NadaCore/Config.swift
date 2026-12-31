import Foundation

public struct ConfigEntry: Equatable, Sendable {
    public let key: String
    public let value: String
    public let line: Int
    public let file: String?
}

public struct ConfigError: Equatable, Sendable {
    let file: String?
    let line: Int
    let problem: Text

    public func message(_ language: Language) -> String {
        Strings.inFile(file, line: line, problem)[language]
    }
}

public struct Config: Sendable {
    public static let keys = [
        "theme", "background", "foreground", "font-family",
        "unfocused-split-opacity", "unfocused-split-fill", "split-divider-color", "split-preserve-zoom",
        "window-save-state", "suspend-tabs-after", "fullscreen", "maximize", "remote-control", "config-file", "keybind",
    ]

    private static let suspensionExample = "# suspend-tabs-after = 6"

    public static func template(_ language: Language) -> String {
        ([
            Strings.configTemplateHeader[language],
            "#",
            "# theme = light:TokyoNight Day,dark:TokyoNight",
            "# background = #1a1b26",
            "# foreground = #c0caf5",
            "# font-family = MonoLisa",
            "# unfocused-split-opacity = 0.7",
            "# unfocused-split-fill = #000000",
            "# split-divider-color = #2b2d3b",
            "# split-preserve-zoom = navigation",
            "# window-save-state = default",
            suspensionExample,
            "# fullscreen = false",
            "# maximize = false",
            "# remote-control = false",
            "# config-file = \(Strings.configTemplateOtherFile[language])",
            "# keybind = ctrl+h=focus_left",
            "#",
            Strings.configTemplateKeybinds[language],
        ] + Command.all.map { "#   \($0.name)  \($0.title[language])" }).joined(separator: "\n") + "\n"
    }

    public static func isTemplate(_ text: String) -> Bool {
        Language.allCases.contains {
            let current = template($0)
            return text == current || text == current.replacingOccurrences(of: suspensionExample + "\n", with: "")
        }
    }

    public let entries: [ConfigEntry]
    public let errors: [ConfigError]
    public let keyBindings: KeyBindings

    public init(text: String, include: (String) -> String? = { _ in nil }) {
        var problems: [ConfigError] = []
        var included: Set<String> = []
        let parsed = Self.parse(text, include: include, included: &included, problems: &problems)
        var valid: [ConfigEntry] = []
        for entry in parsed {
            if Self.accepts(entry) {
                valid.append(entry)
            } else {
                problems.append(ConfigError(file: entry.file, line: entry.line, problem: Strings.notValid(entry.value, for: entry.key)))
            }
        }
        entries = valid
        keyBindings = KeyBindings(entries: valid)
        errors = problems + keyBindings.errors
    }

    public func string(_ key: String) -> String? {
        entries.last { $0.key == key }?.value
    }

    public func problem(with key: String, _ problem: Text) -> ConfigError? {
        entries.last { $0.key == key }.map { ConfigError(file: $0.file, line: $0.line, problem: problem) }
    }

    public var theme: ThemeChoice {
        ThemeChoice(value: string("theme"))
    }

    public var background: RGB? {
        string("background").flatMap(RGB.init(hex:))
    }

    public var foreground: RGB? {
        string("foreground").flatMap(RGB.init(hex:))
    }

    public var fontFamily: String? {
        string("font-family")
    }

    public var unfocusedSplitOpacity: Double {
        min(1, max(0.15, string("unfocused-split-opacity").flatMap(Double.init) ?? 0.7))
    }

    public var unfocusedSplitFill: RGB? {
        string("unfocused-split-fill").flatMap(RGB.init(hex:))
    }

    public var splitDividerColor: RGB? {
        string("split-divider-color").flatMap(RGB.init(hex:))
    }

    public var preservesZoomOnNavigation: Bool {
        string("split-preserve-zoom") == "navigation"
    }

    public var restoresWindows: Bool {
        string("window-save-state") != "never"
    }

    public var suspendsTabsAfter: TimeInterval? {
        let value = string("suspend-tabs-after") ?? "6"
        return value == "never" ? nil : Double(value).map { $0 * 3600 }
    }

    public var startsFullscreen: Bool {
        string("fullscreen") == "true"
    }

    public var startsMaximized: Bool {
        string("maximize") == "true"
    }

    public var remoteAccess: RemoteAccess {
        string("remote-control").flatMap(RemoteAccess.init) ?? .off
    }

    public static func shared(_ text: String) -> String {
        lines(text).filter { !setsRemoteControl($0) }.joined(separator: "\n")
    }

    public static func receiving(_ text: String, over local: String) -> String {
        (lines(local).filter(setsRemoteControl).map(String.init) + [text]).joined(separator: "\n")
    }

    private static func lines(_ text: String) -> [Substring] {
        text.split(separator: "\n", omittingEmptySubsequences: false)
    }

    private static func setsRemoteControl(_ line: Substring) -> Bool {
        guard let separator = line.firstIndex(of: "=") else { return false }
        return line[..<separator].trimmingCharacters(in: .whitespaces) == "remote-control"
    }

    private static func accepts(_ entry: ConfigEntry) -> Bool {
        switch entry.key {
        case "unfocused-split-opacity": Double(entry.value) != nil
        case "background", "foreground", "unfocused-split-fill", "split-divider-color": RGB(hex: entry.value) != nil
        case "split-preserve-zoom": ["navigation", "no-navigation"].contains(entry.value)
        case "window-save-state": ["default", "never", "always"].contains(entry.value)
        case "suspend-tabs-after": entry.value == "never" || Double(entry.value).map { $0 > 0 && $0.isFinite } == true
        case "fullscreen", "maximize": ["true", "false"].contains(entry.value)
        case "remote-control": RemoteAccess(rawValue: entry.value) != nil
        default: true
        }
    }

    private static func parse(
        _ text: String,
        from name: String? = nil,
        include: (String) -> String?,
        included: inout Set<String>,
        problems: inout [ConfigError]
    ) -> [ConfigEntry] {
        var entries: [ConfigEntry] = []
        var files: [(path: String, line: Int)] = []
        for (index, raw) in text.split(separator: "\n", omittingEmptySubsequences: false).enumerated() {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty || line.hasPrefix("#") { continue }
            guard let separator = line.firstIndex(of: "=") else {
                problems.append(ConfigError(file: name, line: index + 1, problem: Strings.missingEquals))
                continue
            }
            let key = line[..<separator].trimmingCharacters(in: .whitespaces)
            var value = line[line.index(after: separator)...].trimmingCharacters(in: .whitespaces)
            if value.count >= 2, value.hasPrefix("\""), value.hasSuffix("\"") { value = String(value.dropFirst().dropLast()) }
            guard keys.contains(key) else {
                problems.append(ConfigError(file: name, line: index + 1, problem: Strings.unknownOption(key)))
                continue
            }
            if key == "config-file" {
                files.append((value, index + 1))
            } else if value.isEmpty {
                entries.removeAll { $0.key == key }
            } else {
                entries.append(ConfigEntry(key: key, value: value, line: index + 1, file: name))
            }
        }
        for file in files {
            let optional = file.path.hasPrefix("?")
            let path = optional ? String(file.path.dropFirst()) : file.path
            guard included.insert(path).inserted else { continue }
            if let nested = include(path) {
                let nestedEntries = parse(nested, from: path, include: include, included: &included, problems: &problems)
                entries += nestedEntries.filter { $0.key != "remote-control" }
                if nestedEntries.contains(where: { $0.key == "remote-control" }) {
                    problems.append(ConfigError(file: name, line: file.line, problem: Strings.onlyInMainFile(path)))
                }
            } else if !optional {
                problems.append(ConfigError(file: name, line: file.line, problem: Strings.unreadableFile(path)))
            }
        }
        return entries
    }
}
