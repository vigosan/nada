import Foundation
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
}
