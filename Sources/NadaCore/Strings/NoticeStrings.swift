extension Strings {
    public static let noVideo = Text(en: "No video found on this page", es: "No se encuentra ningún vídeo en esta página")
    public static let addressCopied = Text(en: "Address copied", es: "Dirección copiada")
    public static let noClosedTabs = Text(en: "No closed tabs to reopen", es: "No hay pestañas cerradas que reabrir")
    public static let noRoomForPane = Text(en: "No room for another pane here", es: "Aquí no cabe otro panel")
    public static let configReloaded = Text(en: "Configuration reloaded", es: "Configuración recargada")
    public static let configErrors = Text(en: "Errors in the configuration", es: "Errores en la configuración")

    public static func notFound(_ text: String) -> Text {
        Text(en: "\"\(text)\" is not on this page", es: "«\(text)» no está en esta página")
    }

    public static func configHasErrors(_ count: Int, shortcut: String) -> Text {
        let command = shortcut.isEmpty ? Text(en: "Reload configuration", es: "Recargar configuración") : Text(shortcut)
        return Text(
            en: "\(count == 1 ? "The configuration has an error" : "The configuration has \(count) errors"). See with \(command[.en])",
            es: "\(count == 1 ? "La configuración tiene un error" : "La configuración tiene \(count) errores"). Se ve con \(command[.es])"
        )
    }

    public static func inFile(_ file: String?, line: Int, _ problem: Text) -> Text {
        let place = file.map { "\($0), " } ?? ""
        return Text(en: "\(place)line \(line): \(problem[.en])", es: "\(place)línea \(line): \(problem[.es])")
    }

    static func notValid(_ value: String, for key: String) -> Text {
        Text(en: "\"\(value)\" is not valid for \(key)", es: "«\(value)» no vale para \(key)")
    }

    static let missingEquals = Text(en: "\"=\" is missing", es: "falta «=»")

    static func unknownOption(_ key: String) -> Text {
        Text(en: "unknown option \"\(key)\"", es: "opción desconocida «\(key)»")
    }

    static func onlyInMainFile(_ path: String) -> Text {
        Text(
            en: "remote-control only works in the main file, not in \"\(path)\"",
            es: "remote-control solo vale en el archivo principal, no en «\(path)»"
        )
    }

    static func unreadableFile(_ path: String) -> Text {
        Text(en: "can't read \"\(path)\"", es: "no se puede leer «\(path)»")
    }

    static func invalidShortcut(_ value: String) -> Text {
        Text(en: "invalid shortcut \"\(value)\"", es: "atajo no válido «\(value)»")
    }

    static func invalidCombination(_ value: String) -> Text {
        Text(en: "invalid combination \"\(value)\"", es: "combinación no válida «\(value)»")
    }

    static func unknownCommand(_ name: String) -> Text {
        Text(en: "unknown command \"\(name)\"", es: "orden desconocida «\(name)»")
    }

    public static func themeNotFound(_ name: String) -> Text {
        Text(en: "theme \"\(name)\" not found", es: "no se encuentra el tema «\(name)»")
    }

    public static func fontNotFound(_ name: String) -> Text {
        Text(en: "font \"\(name)\" not found", es: "no se encuentra la fuente «\(name)»")
    }
}
