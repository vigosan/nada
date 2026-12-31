import Foundation
import JavaScriptCore
import Testing
@testable import NadaCore

@Suite("Lo que estorba en un sitio se apaga solo en ese sitio")
struct SiteExceptionsTests {
    private func url(_ text: String) -> URL { URL(string: text)! }

    @Test("un sitio es su dominio, con o sin www, y solo las webs tienen sitio")
    func siteIsTheHost() {
        #expect(SiteExceptions.site(of: url("https://www.YouTube.com/watch?v=1")) == "youtube.com")
        #expect(SiteExceptions.site(of: url("http://localhost:3000/a")) == "localhost")
        #expect(SiteExceptions.site(of: url("about:blank")) == nil)
        #expect(SiteExceptions.site(of: nil) == nil)
    }

    @Test("apagar en un sitio no afecta a los demás, y se puede volver a encender")
    func togglingIsPerSite() {
        var exceptions = SiteExceptions(sites: [])
        exceptions.toggle("youtube.com")
        #expect(exceptions.contains(url("https://www.youtube.com/")))
        #expect(!exceptions.contains(url("https://music.youtube.com/")))
        #expect(!exceptions.contains(url("https://otro.es/")))
        exceptions.toggle("youtube.com")
        #expect(exceptions.sites.isEmpty)
    }

    @Test("un arreglo para una web no se ejecuta donde se ha apagado", arguments: [
        ("www.youtube.com", false), ("youtube.com", false), ("music.youtube.com", true), ("otro.es", true),
    ])
    func scriptsSkipExceptedSites(host: String, runs: Bool) throws {
        let context = try #require(JSContext())
        context.evaluateScript("var ran = false; var location = { hostname: '\(host)' }")
        context.evaluateScript(SiteExceptions(sites: ["youtube.com"]).skipping("(() => { ran = true })();"))
        #expect(context.evaluateScript("ran").toBool() == runs)
        context.evaluateScript(SiteExceptions(sites: []).skipping("ran = 'siempre'"))
        #expect(context.evaluateScript("ran").toString() == "siempre")
    }
}
