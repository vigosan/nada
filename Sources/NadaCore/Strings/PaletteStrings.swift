extension Strings {
    public static let settings = Text(en: "Settings", es: "Ajustes")
    public static let keyboardShortcuts = Text(en: "Keyboard shortcuts", es: "Atajos de teclado")
    public static let editKeyboardShortcuts = Text(en: "Edit keyboard shortcuts", es: "Editar atajos de teclado")
    public static let nextMatch = Text(en: "Next match", es: "Siguiente coincidencia")
    public static let previousMatch = Text(en: "Previous match", es: "Coincidencia anterior")
    public static let removeBookmark = Text(en: "Remove from bookmarks", es: "Quitar de marcadores")
    public static let uncategorized = Text(en: "Uncategorized", es: "Sin categoría")
    public static let renameCategory = Text(en: "Rename category", es: "Renombrar categoría")
    public static let cancelDownload = Text(en: "Cancel download", es: "Cancelar descarga")
    public static let open = Text(en: "Open", es: "Abrir")
    public static let showInFinder = Text(en: "Show in Finder", es: "Mostrar en Finder")
    public static let downloadFinished = Text(en: "Done ›", es: "Hecha ›")
    public static let downloadFailed = Text(en: "Failed", es: "Falló")
    public static let downloadCancelled = Text(en: "Cancelled", es: "Cancelada")
    public static let clearList = Text(en: "Clear list", es: "Vaciar lista")
    public static let privateWindow = Text(en: "Private", es: "Privada")
    public static let newTab = Text(en: "New tab", es: "Pestaña nueva")
    public static let palettePlaceholder = Text(en: "URL, search, tab or command…", es: "URL, búsqueda, pestaña u orden…")
    public static let findInPage = Text(en: "Find in page", es: "Buscar en la página")
    public static let saveBookmarkPlaceholder = Text(
        en: "Save to bookmarks: choose or type a category",
        es: "Guardar en marcadores: elige o escribe una categoría"
    )
    public static let bookmarks = Text(en: "Bookmarks", es: "Marcadores")
    public static let downloads = Text(en: "Downloads", es: "Descargas")
    public static let noDownloads = Text(en: "No downloads", es: "No hay descargas")

    public static func moreTabs(_ count: Int) -> Text {
        count == 1 ? Text(en: "1 more tab", es: "1 pestaña más") : Text(en: "\(count) more tabs", es: "\(count) pestañas más")
    }

    public static func open(_ address: String) -> Text {
        Text(en: "Open \(address)", es: "Abrir \(address)")
    }

    public static func search(_ query: String) -> Text {
        Text(en: "Search \"\(query)\"", es: "Buscar «\(query)»")
    }

    public static func goToTab(_ title: String) -> Text {
        Text(en: "Go to tab: \(title)", es: "Ir a pestaña: \(title)")
    }

    public static func createCategory(_ name: String) -> Text {
        Text(en: "Create category \"\(name)\"", es: "Crear categoría «\(name)»")
    }

    public static func rename(to name: String) -> Text {
        Text(en: "Rename to \"\(name)\"", es: "Renombrar a «\(name)»")
    }

    public static func renamePlaceholder(_ category: String) -> Text {
        Text(en: "Rename \"\(category)\": type the new name", es: "Renombrar «\(category)»: escribe el nombre nuevo")
    }

    public static func path(_ parts: Text...) -> Text {
        Text(en: parts.map { $0[.en] }.joined(separator: " › "), es: parts.map { $0[.es] }.joined(separator: " › "))
    }
}
