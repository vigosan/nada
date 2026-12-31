extension Strings {
    public static let remoteUsage = Text(
        en: """
        usage:
          nada open <address or search>      opens a page
          nada tabs [--json]                 lists the tabs
          nada eval <javascript>             runs a script in the active page
          nada text                          prints the text of the active page
          nada markdown [tab]                prints a tab, by its number, as Markdown
          nada screenshot [file.png]         saves a screenshot of the active page
          nada mcp                           lets an agent list and read the tabs, over MCP
        """,
        es: """
        uso:
          nada open <dirección o búsqueda>   abre una página
          nada tabs [--json]                 lista las pestañas
          nada eval <javascript>             ejecuta un script en la página activa
          nada text                          saca el texto de la página activa
          nada markdown [pestaña]            saca una pestaña, por su número, como Markdown
          nada screenshot [fichero.png]      guarda una captura de la página activa
          nada mcp                           deja que un agente liste y lea las pestañas, por MCP
        """
    )
    public static let nadaCutTheConnection = Text(
        en: "Nada closed the connection without answering",
        es: "Nada cortó la conexión sin contestar"
    )
    public static let unreadableCommand = Text(en: "unreadable command", es: "orden ilegible")
    public static let noWindowThatIsNotPrivate = Text(
        en: "there is no window that is not private",
        es: "no hay ninguna ventana que no sea privada"
    )
    public static let onlyReads = Text(
        en: "Nada only lets other programs read; this needs \"remote-control = true\"",
        es: "Nada solo deja leer a otros programas; esto necesita «remote-control = true»"
    )
    public static let noActivePage = Text(en: "there is no active page", es: "no hay página activa")
    public static let tabNotLoaded = Text(
        en: "that tab is unloaded; switch to it in Nada and try again",
        es: "esa pestaña está descargada; ve a ella en Nada y vuelve a intentarlo"
    )
    public static let screenshotNotPNG = Text(
        en: "the screenshot could not be converted to PNG",
        es: "la captura no se pudo convertir a PNG"
    )

    public static func nadaDoesNotAnswer(config: String, access: RemoteAccess) -> Text {
        Text(
            en: "Nada is not answering. Open it with \"remote-control = \(access.rawValue)\" in \(config)",
            es: "Nada no responde. Ábrelo con «remote-control = \(access.rawValue)» en \(config)"
        )
    }

    public static func noTab(_ number: Int) -> Text {
        Text(en: "there is no tab \(number)", es: "no hay pestaña \(number)")
    }

    public static func cannotOpenAddress(_ address: String) -> Text {
        Text(en: "don't know how to open \"\(address)\"", es: "no sé abrir «\(address)»")
    }
}
