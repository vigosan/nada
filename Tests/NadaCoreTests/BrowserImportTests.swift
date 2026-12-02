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
}
