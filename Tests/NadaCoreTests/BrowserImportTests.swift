import Foundation
import SQLite3
import Testing
@testable import NadaCore

@Suite("Importar de otro navegador trae lo tuyo sin duplicar nada")
struct BrowserImportTests {
    private let github = URL(string: "https://github.com/")!
    private let news = URL(string: "https://news.example.com/")!
    private let t0 = Date(timeIntervalSince1970: 1_000)
    private let t1 = Date(timeIntervalSince1970: 2_000)

    @Test("importar dos veces lo mismo no duplica marcadores ni infla las visitas")
    func importingTwiceChangesNothing() {
        let imported = [Bookmark(url: github, title: "GitHub", category: "Chrome")]
        var bookmarks = Bookmarks()
        #expect(bookmarks.absorb(imported) == 1)
        #expect(bookmarks.absorb(imported) == 0)
        #expect(bookmarks.items.count == 1)

        let visits = [HistoryEntry(url: news, title: "Noticias", visits: 12, lastVisit: t1)]
        var history = History()
        history.absorb(visits)
        history.absorb(visits)
        #expect(history.entries == visits)
    }

    @Test("un marcador que ya tenías en Nada se queda en su categoría")
    func existingBookmarksStay() {
        var bookmarks = Bookmarks()
        bookmarks.save(url: github, title: "Mi GitHub", category: "Trabajo")
        #expect(bookmarks.absorb([Bookmark(url: github, title: "GitHub", category: "Chrome")]) == 0)
        #expect(bookmarks.items == [Bookmark(url: github, title: "Mi GitHub", category: "Trabajo")])
    }

    @Test("del historial se queda lo más grande: más visitas y la visita más reciente, sin pasar del límite")
    func historyKeepsTheLargest() {
        var history = History(capacity: 2)
        history.record(url: news, title: "Noticias", at: t1, newVisit: true)
        history.absorb([
            HistoryEntry(url: news, title: "Noticias viejas", visits: 30, lastVisit: t0),
            HistoryEntry(url: github, title: "GitHub", visits: 2, lastVisit: t0),
            HistoryEntry(url: URL(string: "https://old.example/")!, title: "Viejo", visits: 1, lastVisit: Date(timeIntervalSince1970: 10)),
        ])
        #expect(history.entries.count == 2)
        let merged = history.entries.first { $0.url == news }
        #expect(merged?.visits == 30)
        #expect(merged?.lastVisit == t1)
        #expect(merged?.title == "Noticias")
    }

    @Test("las carpetas de Chrome pasan a categorías con su ruta, y lo suelto va al nombre del navegador")
    func chromiumFoldersBecomeCategories() throws {
        let json = #"""
        {"roots": {
          "bookmark_bar": {"type": "folder", "name": "Bookmarks bar", "children": [
            {"type": "url", "name": "GitHub", "url": "https://github.com/"},
            {"type": "folder", "name": "Trabajo", "children": [
              {"type": "folder", "name": "Clientes", "children": [{"type": "url", "name": "Acme", "url": "https://acme.example/"}]}
            ]}
          ]},
          "other": {"type": "folder", "name": "Other bookmarks", "children": [{"type": "url", "name": "Recetas", "url": "https://recetas.example/"}]},
          "synced": {"type": "folder", "name": "Mobile bookmarks", "children": []}
        }}
        """#
        let bookmarks = try BrowserImport.chromiumBookmarks(Data(json.utf8), browser: "Chrome")
        #expect(bookmarks == [
            Bookmark(url: URL(string: "https://github.com/")!, title: "GitHub", category: "Chrome"),
            Bookmark(url: URL(string: "https://acme.example/")!, title: "Acme", category: "Trabajo › Clientes"),
            Bookmark(url: URL(string: "https://recetas.example/")!, title: "Recetas", category: "Chrome"),
        ])
    }

    @Test("solo entran direcciones web: nada de javascript:, páginas internas del navegador ni direcciones rotas")
    func onlyWebAddressesAreImported() throws {
        let json = #"""
        {"roots": {"bookmark_bar": {"type": "folder", "name": "Bar", "children": [
          {"type": "url", "name": "Bookmarklet", "url": "javascript:alert(1)"},
          {"type": "url", "name": "Ajustes", "url": "chrome://settings"},
          {"type": "url", "name": "Roto", "url": "no es una dirección"},
          {"type": "url", "name": "Bien", "url": "http://example.com/"}
        ]}}}
        """#
        let bookmarks = try BrowserImport.chromiumBookmarks(Data(json.utf8), browser: "Brave")
        #expect(bookmarks.map(\.title) == ["Bien"])
    }

    @Test("los marcadores de Safari conservan sus carpetas y la lista de lectura tiene su propia categoría")
    func safariBookmarksAndReadingList() throws {
        let plist: [String: Any] = ["WebBookmarkType": "WebBookmarkTypeList", "Children": [
            ["WebBookmarkType": "WebBookmarkTypeList", "Title": "BookmarksBar", "Children": [
                ["WebBookmarkType": "WebBookmarkTypeLeaf", "URLString": "https://github.com/", "URIDictionary": ["title": "GitHub"]],
                ["WebBookmarkType": "WebBookmarkTypeList", "Title": "Viajes", "Children": [
                    ["WebBookmarkType": "WebBookmarkTypeLeaf", "URLString": "https://trenes.example/", "URIDictionary": ["title": "Trenes"]],
                ]],
            ]],
            ["WebBookmarkType": "WebBookmarkTypeList", "Title": "com.apple.ReadingList", "Children": [
                ["WebBookmarkType": "WebBookmarkTypeLeaf", "URLString": "https://articulo.example/", "URIDictionary": ["title": "Artículo"]],
            ]],
        ]]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
        let bookmarks = try BrowserImport.safariBookmarks(data, readingList: "Lista de lectura")
        #expect(bookmarks == [
            Bookmark(url: URL(string: "https://github.com/")!, title: "GitHub", category: "Safari"),
            Bookmark(url: URL(string: "https://trenes.example/")!, title: "Trenes", category: "Viajes"),
            Bookmark(url: URL(string: "https://articulo.example/")!, title: "Artículo", category: "Lista de lectura"),
        ])
    }

    private func database(_ statements: [String]) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "nada-import-\(UUID().uuidString).db")
        var handle: OpaquePointer?
        try #require(sqlite3_open(url.path, &handle) == SQLITE_OK)
        defer { sqlite3_close(handle) }
        for statement in statements {
            try #require(sqlite3_exec(handle, statement, nil, nil, nil) == SQLITE_OK, "\(statement)")
        }
        return url
    }

    @Test("las fechas de Chrome (microsegundos desde 1601) y Safari (segundos desde 2001) llegan bien, y lo oculto de Chrome no entra")
    func chromiumAndSafariTimes() throws {
        let chrome = try database([
            "CREATE TABLE urls(id INTEGER PRIMARY KEY AUTOINCREMENT,url LONGVARCHAR,title LONGVARCHAR,visit_count INTEGER DEFAULT 0 NOT NULL,typed_count INTEGER DEFAULT 0 NOT NULL,last_visit_time INTEGER NOT NULL,hidden INTEGER DEFAULT 0 NOT NULL)",
            "INSERT INTO urls (url, title, visit_count, last_visit_time, hidden) VALUES ('https://news.example.com/', 'Noticias', 12, 13_380_000_000_000_000, 0)",
            "INSERT INTO urls (url, title, visit_count, last_visit_time, hidden) VALUES ('https://hidden.example/', 'Oculta', 3, 13_380_000_000_000_000, 1)",
            "INSERT INTO urls (url, title, visit_count, last_visit_time, hidden) VALUES ('chrome://settings/', 'Ajustes', 3, 13_380_000_000_000_000, 0)",
        ])
        let fromChrome = try BrowserImport.chromiumHistory(at: chrome)
        #expect(fromChrome == [HistoryEntry(
            url: URL(string: "https://news.example.com/")!, title: "Noticias", visits: 12,
            lastVisit: Date(timeIntervalSince1970: 13_380_000_000 - 11_644_473_600)
        )])

        let safari = try database([
            "CREATE TABLE history_items (id INTEGER PRIMARY KEY AUTOINCREMENT,url TEXT NOT NULL UNIQUE,domain_expansion TEXT NULL,visit_count INTEGER NOT NULL,daily_visit_counts BLOB NOT NULL,weekly_visit_counts BLOB NULL,autocomplete_triggers BLOB NULL,should_recompute_derived_visit_counts INTEGER NOT NULL,visit_count_score INTEGER NOT NULL,status_code INTEGER NOT NULL DEFAULT 0)",
            "CREATE TABLE history_visits (id INTEGER PRIMARY KEY AUTOINCREMENT,history_item INTEGER NOT NULL,visit_time REAL NOT NULL,title TEXT NULL,load_successful BOOLEAN NOT NULL DEFAULT 1)",
            "INSERT INTO history_items (id, url, visit_count, daily_visit_counts, should_recompute_derived_visit_counts, visit_count_score) VALUES (1, 'https://github.com/', 7, x'', 0, 0)",
            "INSERT INTO history_visits (history_item, visit_time, title) VALUES (1, 700000000, 'GitHub antiguo')",
            "INSERT INTO history_visits (history_item, visit_time, title) VALUES (1, 800000000, 'GitHub')",
        ])
        let fromSafari = try BrowserImport.safariHistory(at: safari)
        #expect(fromSafari == [HistoryEntry(
            url: URL(string: "https://github.com/")!, title: "GitHub", visits: 7,
            lastVisit: Date(timeIntervalSinceReferenceDate: 800_000_000)
        )])
    }

    @Test("se ofrece importar solo de los navegadores que han dejado datos en este Mac, y Safari siempre")
    func onlyBrowsersWithDataAreOffered() {
        let home = URL(fileURLWithPath: "/Users/ana")
        let present: Set<String> = [
            "/Users/ana/Library/Application Support/BraveSoftware/Brave-Browser/Default/History",
            "/Users/ana/Library/Application Support/Google/Chrome/Default/Bookmarks",
        ]
        let sources = ImportSource.available(home: home) { present.contains($0.path) }
        #expect(sources == [.chrome, .brave, .safari])
        #expect(ImportSource.chrome.bookmarks(home: home).path == "/Users/ana/Library/Application Support/Google/Chrome/Default/Bookmarks")
        #expect(ImportSource.safari.history(home: home).path == "/Users/ana/Library/Safari/History.db")
        #expect(Strings.importFrom(ImportSource.brave.name)[.en] == "Import from Brave")
        #expect(Strings.importFrom(ImportSource.brave.name)[.es] == "Importar de Brave")
    }

    @Test("el resumen dice cuánto se ha traído, para saber que ha funcionado")
    func summaryCountsWhatCameIn() {
        #expect(Strings.imported(bookmarks: 70, pages: 811, from: "Safari")[.es] == "Safari: 70 marcadores y 811 páginas del historial")
        #expect(Strings.imported(bookmarks: 1, pages: 1, from: "Chrome")[.en] == "Chrome: 1 bookmark and 1 history page")
    }

    @Test("el último paso de la guía recuerda que se puede importar si hay otro navegador")
    func guideMentionsImport() {
        let keys = Guide.keys(bindings: KeyBindings(config: ""), vimKeys: true, split: .horizontal)
        let html = GuidePage.html(keys: keys, language: .es, background: "#000000", foreground: "#ffffff", accent: "#ff0000", importFrom: "Chrome")
        #expect(html.contains("Importar de Chrome"))
        let none = GuidePage.html(keys: keys, language: .es, background: "#000000", foreground: "#ffffff", accent: "#ff0000", importFrom: nil)
        #expect(!none.contains("Importar de"))
    }

    @Test("lo importado cuenta como visto al importar, para que un borrado de historial anterior no lo elimine al sincronizar")
    func importedHistorySurvivesAnEarlierClear() {
        let cleared = Date(timeIntervalSince1970: 5_000)
        let imported = BrowserImport.seen([HistoryEntry(url: news, title: "Noticias", visits: 12, lastVisit: t0)], at: Date(timeIntervalSince1970: 9_000))
        var state = SyncState(device: "A")
        state.history = imported
        #expect(Sync.history(of: [state], cleared: cleared).entries.map(\.url) == [news])
        #expect(imported.first?.visits == 12)
    }

    @Test("el resumen cuenta solo las páginas nuevas, así importar otra vez no parece duplicar el historial")
    func onlyNewPagesAreCounted() {
        var history = History()
        let visits = [HistoryEntry(url: news, title: "Noticias", visits: 12, lastVisit: t1)]
        #expect(history.absorb(visits) == 1)
        #expect(history.absorb(visits) == 0)
    }

    @Test("un marcador sin título se enseña con el nombre del sitio, no como una fila vacía")
    func untitledBookmarksUseTheSite() throws {
        let json = #"{"roots": {"bookmark_bar": {"type": "folder", "name": "Bar", "children": [{"type": "url", "name": "", "url": "https://github.com/"}]}}}"#
        #expect(try BrowserImport.chromiumBookmarks(Data(json.utf8), browser: "Chrome").first?.title == "github.com")
    }

    @Test("leer Safari sin Acceso total al disco se reconoce como falta de permiso, y que no haya archivos no lo es")
    func permissionErrorsAreRecognised() {
        #expect(BrowserImport.isPermissionDenied(CocoaError(.fileReadNoPermission)))
        #expect(BrowserImport.isPermissionDenied(NSError(domain: NSPOSIXErrorDomain, code: Int(EPERM))))
        #expect(BrowserImport.isPermissionDenied(BrowserImport.UnreadableDatabase(path: "/x", denied: true)))
        #expect(!BrowserImport.isPermissionDenied(CocoaError(.fileReadNoSuchFile)))
        #expect(!BrowserImport.isPermissionDenied(BrowserImport.UnreadableDatabase(path: "/x", denied: false)))
    }
}
