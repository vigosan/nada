public struct KeyCombo: Equatable, Sendable {
    public struct Modifiers: OptionSet, Equatable, Sendable {
        public let rawValue: Int
        public static let control = Modifiers(rawValue: 1)
        public static let option = Modifiers(rawValue: 2)
        public static let shift = Modifiers(rawValue: 4)
        public static let command = Modifiers(rawValue: 8)

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }
    }

    public let key: String
    public let modifiers: Modifiers

    public init?(_ text: String) {
        let parts = text.lowercased().split(separator: "+", omittingEmptySubsequences: false).map(String.init)
        guard let typed = parts.last else { return nil }
        let key = typed == "enter" ? "return" : typed
        guard key.count == 1 || Self.namedKeys[key] != nil else { return nil }
        var modifiers: Modifiers = []
        for name in parts.dropLast() {
            guard let modifier = Self.modifierNames[name] else { return nil }
            modifiers.insert(modifier)
        }
        guard !modifiers.isDisjoint(with: [.command, .control, .option]) else { return nil }
        self.key = key
        self.modifiers = modifiers
    }

    public var label: String {
        let symbols: [(Modifiers, String)] = [(.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")]
        return symbols.filter { modifiers.contains($0.0) }.map(\.1).joined() + (Self.namedKeys[key] ?? key.uppercased())
    }

    private static let namedKeys = [
        "left": "←", "right": "→", "up": "↑", "down": "↓", "return": "↩", "tab": "⇥", "plus": "+",
    ]
    private static let modifierNames: [String: Modifiers] = [
        "cmd": .command, "command": .command, "super": .command,
        "ctrl": .control, "control": .control,
        "opt": .option, "option": .option, "alt": .option,
        "shift": .shift,
    ]
}

public enum CommandGroup: CaseIterable, Equatable, Sendable {
    case page
    case tabs
    case panes
    case window

    public var title: Text {
        switch self {
        case .page: Text(en: "Page", es: "Página")
        case .tabs: Text(en: "Tabs", es: "Pestañas")
        case .panes: Text(en: "Panes", es: "Paneles")
        case .window: Text(en: "Window", es: "Ventana")
        }
    }
}

public struct Command: Sendable {
    public let name: String
    public let group: CommandGroup
    public let title: Text
    public let action: PaletteAction

    public static let all: [Command] = [
        Command(name: "palette", group: .page, title: Text(en: "Command palette", es: "Paleta de órdenes"), action: .togglePalette),
        Command(name: "open_location", group: .page, title: Text(en: "Open location", es: "Abrir dirección"), action: .openLocation),
        Command(name: "copy_url", group: .page, title: Text(en: "Copy address", es: "Copiar dirección"), action: .copyAddress),
        Command(name: "new_tab", group: .tabs, title: Text(en: "New tab", es: "Pestaña nueva"), action: .newTab),
        Command(name: "new_window", group: .window, title: Text(en: "New window", es: "Ventana nueva"), action: .newWindow(private: false)),
        Command(name: "new_private_window", group: .window, title: Text(en: "New private window", es: "Ventana privada nueva"), action: .newWindow(private: true)),
        Command(name: "close", group: .tabs, title: Text(en: "Close pane or tab", es: "Cerrar panel o pestaña"), action: .closeTab),
        Command(name: "reload", group: .page, title: Text(en: "Reload", es: "Recargar"), action: .reload),
        Command(name: "back", group: .page, title: Text(en: "Back", es: "Atrás"), action: .back),
        Command(name: "forward", group: .page, title: Text(en: "Forward", es: "Adelante"), action: .forward),
        Command(name: "dev_tools", group: .window, title: Text(en: "Developer tools", es: "Herramientas de desarrollador"), action: .toggleDevTools),
        Command(name: "settings", group: .window, title: Text(en: "Settings", es: "Ajustes"), action: .openSettings),
        Command(name: "default_browser", group: .window, title: Text(en: "Make Nada the default browser", es: "Usar Nada como navegador por defecto"), action: .makeDefaultBrowser),
        Command(name: "split_right", group: .panes, title: Text(en: "Split right", es: "Dividir a la derecha"), action: .split(.horizontal)),
        Command(name: "split_down", group: .panes, title: Text(en: "Split down", es: "Dividir abajo"), action: .split(.vertical)),
        Command(name: "focus_left", group: .panes, title: Text(en: "Go to the pane on the left", es: "Ir al panel de la izquierda"), action: .focusPane(.left)),
        Command(name: "focus_right", group: .panes, title: Text(en: "Go to the pane on the right", es: "Ir al panel de la derecha"), action: .focusPane(.right)),
        Command(name: "focus_up", group: .panes, title: Text(en: "Go to the pane above", es: "Ir al panel de arriba"), action: .focusPane(.up)),
        Command(name: "focus_down", group: .panes, title: Text(en: "Go to the pane below", es: "Ir al panel de abajo"), action: .focusPane(.down)),
        Command(name: "focus_next", group: .panes, title: Text(en: "Go to the next pane", es: "Ir al panel siguiente"), action: .cyclePane(forward: true)),
        Command(name: "focus_previous", group: .panes, title: Text(en: "Go to the previous pane", es: "Ir al panel anterior"), action: .cyclePane(forward: false)),
        Command(name: "resize_left", group: .panes, title: Text(en: "Move divider left", es: "Mover divisor a la izquierda"), action: .resizePane(.left)),
        Command(name: "resize_right", group: .panes, title: Text(en: "Move divider right", es: "Mover divisor a la derecha"), action: .resizePane(.right)),
        Command(name: "resize_up", group: .panes, title: Text(en: "Move divider up", es: "Mover divisor arriba"), action: .resizePane(.up)),
        Command(name: "resize_down", group: .panes, title: Text(en: "Move divider down", es: "Mover divisor abajo"), action: .resizePane(.down)),
        Command(name: "zoom_pane", group: .panes, title: Text(en: "Zoom or restore pane", es: "Ampliar o restaurar panel"), action: .zoomPane),
        Command(name: "fullscreen", group: .window, title: Text(en: "Full screen", es: "Pantalla completa"), action: .toggleFullscreen),
        Command(name: "cycle_window_size", group: .window, title: Text(en: "Cycle window size", es: "Cambiar el tamaño de la ventana"), action: .cycleWindowSize),
        Command(name: "open_config", group: .window, title: Text(en: "Open config file", es: "Abrir archivo de configuración"), action: .editKeyBindings),
        Command(name: "reload_config", group: .window, title: Text(en: "Reload configuration", es: "Recargar configuración"), action: .reloadConfig),
        Command(name: "next_tab", group: .tabs, title: Text(en: "Next tab", es: "Pestaña siguiente"), action: .nextTab),
        Command(name: "previous_tab", group: .tabs, title: Text(en: "Previous tab", es: "Pestaña anterior"), action: .previousTab),
        Command(name: "reopen_tab", group: .tabs, title: Text(en: "Reopen closed tab", es: "Reabrir pestaña cerrada"), action: .reopenTab),
        Command(name: "move_tab_left", group: .tabs, title: Text(en: "Move tab left", es: "Mover pestaña a la izquierda"), action: .moveTab(forward: false)),
        Command(name: "move_tab_right", group: .tabs, title: Text(en: "Move tab right", es: "Mover pestaña a la derecha"), action: .moveTab(forward: true)),
        Command(name: "duplicate_tab", group: .tabs, title: Text(en: "Duplicate tab", es: "Duplicar pestaña"), action: .duplicateTab),
        Command(name: "equalize_panes", group: .panes, title: Text(en: "Make panes equal", es: "Igualar paneles"), action: .equalizePanes),
        Command(name: "zoom_in", group: .page, title: Text(en: "Zoom in", es: "Acercar página"), action: .zoomIn),
        Command(name: "zoom_out", group: .page, title: Text(en: "Zoom out", es: "Alejar página"), action: .zoomOut),
        Command(name: "reset_zoom", group: .page, title: Text(en: "Actual size", es: "Tamaño real de la página"), action: .resetZoom),
        Command(name: "find", group: .page, title: Text(en: "Find in page", es: "Buscar en la página"), action: .startFind),
        Command(name: "find_next", group: .page, title: Text(en: "Next match", es: "Siguiente coincidencia"), action: .findNext),
        Command(name: "find_previous", group: .page, title: Text(en: "Previous match", es: "Coincidencia anterior"), action: .findPrevious),
        Command(name: "clear_history", group: .page, title: Text(en: "Clear history", es: "Borrar historial"), action: .clearHistory),
        Command(name: "clear_site_data", group: .page, title: Text(en: "Clear cookies and site data", es: "Borrar cookies y datos de sitios"), action: .clearSiteData),
        Command(name: "site_permissions", group: .page, title: Strings.sitePermissions, action: .openPermissions),
        Command(name: "print", group: .page, title: Text(en: "Print or save as PDF", es: "Imprimir o guardar como PDF"), action: .printPage),
        Command(name: "pause_media", group: .page, title: Text(en: "Pause everything playing", es: "Pausar todo lo que suena"), action: .pauseMedia),
        Command(name: "fill_video", group: .page, title: Text(en: "Fill the window with the video", es: "Vídeo a toda la ventana"), action: .fillVideo),
        Command(name: "reader_mode", group: .page, title: Strings.readerMode, action: .toggleReader),
        Command(name: "picture_in_picture", group: .page, title: Text(en: "Floating video", es: "Vídeo flotante"), action: .pictureInPicture),
        Command(name: "faster_video", group: .page, title: Text(en: "Speed video up", es: "Acelerar vídeo"), action: .playbackSpeed(faster: true)),
        Command(name: "slower_video", group: .page, title: Text(en: "Slow video down", es: "Frenar vídeo"), action: .playbackSpeed(faster: false)),
        Command(name: "bookmarks", group: .page, title: Text(en: "Bookmarks", es: "Marcadores"), action: .openBookmarks),
        Command(name: "bookmark_page", group: .page, title: Text(en: "Save to bookmarks", es: "Guardar en marcadores"), action: .bookmarkPage),
        Command(name: "downloads", group: .page, title: Text(en: "Downloads", es: "Descargas"), action: .openDownloads),
        Command(name: "guide", group: .window, title: Strings.guide, action: .openGuide),
    ] + (1...9).map { Command(name: "goto_tab:\($0)", group: .tabs, title: Text(en: "Tab \($0)", es: "Pestaña \($0)"), action: .selectTab($0 - 1)) }
}

public struct KeyBindings: Sendable {
    public private(set) var bindings: [(combo: KeyCombo, action: PaletteAction)] = []
    public private(set) var errors: [ConfigError] = []

    public init(config: String) {
        self.init(entries: Config(text: config).entries)
    }

    public init(entries: [ConfigEntry]) {
        for (combo, name) in Self.defaults {
            bind(combo, to: name, entry: nil)
        }
        for entry in entries where entry.key == "keybind" {
            if entry.value == "clear" {
                bindings = []
            } else if let separator = entry.value.lastIndex(of: "=") {
                bind(
                    entry.value[..<separator].trimmingCharacters(in: .whitespaces),
                    to: entry.value[entry.value.index(after: separator)...].trimmingCharacters(in: .whitespaces),
                    entry: entry
                )
            } else {
                errors.append(ConfigError(file: entry.file, line: entry.line, problem: Strings.invalidShortcut(entry.value)))
            }
        }
    }

    public func action(for combo: KeyCombo) -> PaletteAction? {
        bindings.first { $0.combo == combo }?.action
    }

    public func label(for action: PaletteAction) -> String {
        bindings.last { $0.action == action }?.combo.label ?? ""
    }

    private mutating func bind(_ comboText: String, to name: String, entry: ConfigEntry?) {
        guard let combo = KeyCombo(comboText) else {
            errors.append(ConfigError(file: entry?.file, line: entry?.line ?? 0, problem: Strings.invalidCombination(comboText)))
            return
        }
        if name == "unbind" {
            bindings.removeAll { $0.combo == combo }
            return
        }
        guard let action = Command.all.first(where: { $0.name == name })?.action else {
            errors.append(ConfigError(file: entry?.file, line: entry?.line ?? 0, problem: Strings.unknownCommand(name)))
            return
        }
        bindings.removeAll { $0.combo == combo }
        bindings.append((combo, action))
    }

    private static let defaults: [(String, String)] = [
        ("cmd+k", "palette"), ("cmd+l", "open_location"), ("cmd+shift+c", "copy_url"), ("cmd+t", "new_tab"), ("cmd+n", "new_window"), ("cmd+shift+n", "new_private_window"),
        ("cmd+w", "close"),
        ("cmd+r", "reload"), ("cmd+left", "back"), ("cmd+right", "forward"), ("cmd+opt+i", "dev_tools"),
        ("cmd+,", "settings"), ("cmd+shift+,", "reload_config"), ("cmd+d", "split_right"), ("cmd+shift+d", "split_down"),
        ("cmd+opt+left", "focus_left"), ("cmd+opt+right", "focus_right"),
        ("cmd+opt+up", "focus_up"), ("cmd+opt+down", "focus_down"),
        ("cmd+]", "focus_next"), ("cmd+[", "focus_previous"),
        ("cmd+ctrl+left", "resize_left"), ("cmd+ctrl+right", "resize_right"),
        ("cmd+ctrl+up", "resize_up"), ("cmd+ctrl+down", "resize_down"),
        ("cmd+shift+return", "zoom_pane"), ("cmd+return", "fullscreen"),
        ("cmd+shift+]", "next_tab"), ("cmd+shift+[", "previous_tab"),
        ("ctrl+tab", "next_tab"), ("ctrl+shift+tab", "previous_tab"),
        ("cmd+opt+shift+left", "move_tab_left"), ("cmd+opt+shift+right", "move_tab_right"),
        ("cmd+shift+t", "reopen_tab"), ("cmd+ctrl+=", "equalize_panes"), ("cmd+ctrl+0", "cycle_window_size"),
        ("cmd+=", "zoom_in"), ("cmd+plus", "zoom_in"), ("cmd+-", "zoom_out"), ("cmd+0", "reset_zoom"),
        ("cmd+p", "print"), ("cmd+b", "bookmark_page"), ("cmd+opt+b", "bookmarks"), ("cmd+opt+l", "downloads"),
        ("cmd+f", "find"), ("cmd+shift+f", "fill_video"), ("cmd+opt+r", "reader_mode"), ("cmd+opt+p", "picture_in_picture"), ("cmd+opt+.", "faster_video"), ("cmd+opt+,", "slower_video"), ("cmd+g", "find_next"), ("cmd+shift+g", "find_previous"),
    ] + (1...9).map { ("cmd+\($0)", "goto_tab:\($0)") }
}
