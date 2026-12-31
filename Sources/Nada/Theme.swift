import AppKit
import NadaCore

enum Theme {
    static var colors = ThemeColors.fallback
    static var name = "nada"

    static var window: NSColor { color(colors.background) }
    static var bar: NSColor { color(colors.bar) }
    static var raised: NSColor { color(colors.raised) }
    static var text: NSColor { color(colors.foreground) }
    static var accent: NSColor { color(colors.accent) }
    static var dim: NSColor { color(colors.dim) }

    static var veil = NSColor.black
    static var divider = NSColor.black
    static var fontFamily: String?
    static var problems: [ConfigError] = []

    static func mono(_ size: CGFloat) -> NSFont {
        fontFamily.flatMap { NSFont(name: $0, size: size) } ?? .monospacedSystemFont(ofSize: size, weight: .regular)
    }

    static func load(_ config: Config) {
        problems = []
        let dark = NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
        let wanted = config.theme.name(dark: dark)
        let folders = [
            URL.homeDirectory.appending(path: ".config/nada/themes"),
            URL.homeDirectory.appending(path: ".config/ghostty/themes"),
            URL(fileURLWithPath: "/Applications/Ghostty.app/Contents/Resources/ghostty/themes"),
        ]
        let file = folders.lazy.compactMap { folder in
            (try? FileManager.default.contentsOfDirectory(atPath: folder.path))?
                .first { $0.caseInsensitiveCompare(wanted) == .orderedSame }
                .map { folder.appending(path: $0) }
        }.first
        let text = file.flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ThemeColors.builtIn[wanted.lowercased()]
        if let loaded = text.flatMap(ThemeColors.init(ghostty:)) {
            colors = loaded
            name = wanted
        } else {
            problems += [config.problem(with: "theme", Strings.themeNotFound(wanted))].compactMap { $0 }
            colors = ThemeColors.builtIn[dark ? "nada" : "nada-light"].flatMap(ThemeColors.init(ghostty:)) ?? .fallback
            name = dark ? "nada" : "nada-light"
        }
        finish(config)
    }

    private static func finish(_ config: Config) {
        colors = colors.overriding(background: config.background, foreground: config.foreground)
        fontFamily = config.fontFamily
        if let family = fontFamily, NSFont(name: family, size: 12) == nil {
            problems += [config.problem(with: "font-family", Strings.fontNotFound(family))].compactMap { $0 }
        }
        veil = color(config.unfocusedSplitFill ?? colors.background).withAlphaComponent(1 - config.unfocusedSplitOpacity)
        divider = config.splitDividerColor.map(color) ?? raised
    }

    private static func color(_ rgb: RGB) -> NSColor {
        NSColor(srgbRed: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
    }

    static func label(_ string: String, color: NSColor, font: NSFont) -> NSTextField {
        let label = NSTextField(labelWithString: string)
        label.textColor = color
        label.font = font
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }

    static func row(title: String, shortcut: String, highlighted: Bool, font: NSFont, inset: CGFloat) -> RowView {
        let row = RowView(label: shortcut.isEmpty ? title : "\(title), \(shortcut)", selected: highlighted)
        row.wantsLayer = true
        row.layer?.cornerRadius = 6
        row.layer?.backgroundColor = highlighted ? raised.cgColor : nil
        let titleLabel = label(title, color: highlighted ? text : dim, font: font)
        titleLabel.allowsExpansionToolTips = true
        let shortcutLabel = label(shortcut, color: dim, font: font)
        titleLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        shortcutLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        row.addSubview(titleLabel)
        row.addSubview(shortcutLabel)
        NSLayoutConstraint.activate([
            titleLabel.leadingAnchor.constraint(equalTo: row.leadingAnchor, constant: inset),
            titleLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
            titleLabel.trailingAnchor.constraint(lessThanOrEqualTo: shortcutLabel.leadingAnchor, constant: shortcut.isEmpty ? 0 : -8),
            shortcutLabel.trailingAnchor.constraint(equalTo: row.trailingAnchor, constant: -inset),
            shortcutLabel.centerYAnchor.constraint(equalTo: row.centerYAnchor),
        ])
        return row
    }
}
