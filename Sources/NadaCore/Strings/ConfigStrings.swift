extension Strings {
    public static let configTemplateHeader = Text(
        en: """
        # Nada configuration, with Ghostty's syntax.
        # Remove the # from a line to turn it on and press ⇧⌘, to reload without restarting.
        """,
        es: """
        # Configuración de Nada, con la sintaxis de Ghostty.
        # Quita el # de una línea para activarla y pulsa ⇧⌘, para recargar sin reiniciar.
        """
    )
    public static let configTemplateOtherFile = Text(en: "?another-file", es: "?otro-archivo")
    public static let configTemplateKeybinds = Text(
        en: """
        # In keybind: modifiers cmd, ctrl, opt, shift; single character keys, or left, right, up, down,
        # return, tab, plus. "unbind" frees a combination and "clear" removes every built-in shortcut.
        # Commands:
        """,
        es: """
        # En keybind: modificadores cmd, ctrl, opt, shift; teclas de un carácter, o left, right, up, down,
        # return, tab, plus. «unbind» libera una combinación y «clear» quita todos los atajos de fábrica.
        # Órdenes:
        """
    )
}
