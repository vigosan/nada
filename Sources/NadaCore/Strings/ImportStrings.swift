extension Strings {
    public static let readingList = Text(en: "Reading List", es: "Lista de lectura")
    public static let safariNeedsFullDiskAccess = Text(
        en: "Nada needs Full Disk Access to read Safari",
        es: "Nada necesita Acceso total al disco para leer Safari"
    )
    public static let fullDiskAccessDetail = Text(
        en: "macOS protects Safari's bookmarks and history. In System Settings › Privacy & Security › Full Disk Access, turn on Nada, then run the import again.",
        es: "macOS protege los marcadores y el historial de Safari. En Ajustes del Sistema › Privacidad y seguridad › Acceso total al disco, activa Nada y vuelve a importar."
    )
    public static let openSystemSettings = Text(en: "Open System Settings", es: "Abrir Ajustes del Sistema")
    public static let importFailed = Text(en: "Couldn't import", es: "No se pudo importar")

    public static func importFrom(_ browser: String) -> Text {
        Text(en: "Import from \(browser)", es: "Importar de \(browser)")
    }

    public static func imported(bookmarks: Int, pages: Int, from browser: String) -> Text {
        Text(
            en: "\(browser): \(bookmarks) \(bookmarks == 1 ? "bookmark" : "bookmarks") and \(pages) history \(pages == 1 ? "page" : "pages")",
            es: "\(browser): \(bookmarks) \(bookmarks == 1 ? "marcador" : "marcadores") y \(pages) \(pages == 1 ? "página" : "páginas") del historial"
        )
    }

    public static func comingFrom(_ browser: String, palette: String) -> Text {
        Text(
            en: "Coming from \(browser)? \(palette) › Import from \(browser)",
            es: "¿Vienes de \(browser)? \(palette) › Importar de \(browser)"
        )
    }
}
