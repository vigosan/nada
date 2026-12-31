import Foundation
import Testing
@testable import NadaCore

@Suite("Una extensión se instala pegando su dirección de la tienda de Chrome")
struct ChromeStoreTests {
    private let id = "nngceckbapebfimnlniiiahkandclblb"

    @Test("vale la dirección de la tienda, con o sin parámetros, y también el identificador a secas")
    func findsTheIdentifier() {
        #expect(ChromeStore.identifier(in: "https://chromewebstore.google.com/detail/bitwarden-password-manage/\(id)?hl=es") == id)
        #expect(ChromeStore.identifier(in: "https://chrome.google.com/webstore/detail/\(id)") == id)
        #expect(ChromeStore.identifier(in: "  \(id) ") == id)
    }

    @Test("también vale la página de consentimiento que Google pone delante la primera vez")
    func findsTheIdentifierBehindTheConsentPage() {
        let consent = "https://consent.google.com/m?continue=https://chromewebstore.google.com/detail/bitwarden/\(id)&gl=ES&hl=en-US"
        #expect(ChromeStore.identifier(in: consent) == id)
        #expect(ChromeStore.identifier(in: "https://consent.google.com/m?continue=https://example.com/detail/x/\(id)") == nil)
    }

    @Test("un texto cualquiera no se toma por una extensión")
    func rejectsOtherText() {
        #expect(ChromeStore.identifier(in: "bitwarden") == nil)
        #expect(ChromeStore.identifier(in: "https://example.com/detail/algo/1234") == nil)
        #expect(ChromeStore.identifier(in: "https://chromewebstore.google.com/detail/x/NNGCECKBAPEBFIMNLNIIIAHKANDCLBLZ") == nil)
    }

    @Test("la descarga se pide a la tienda por el identificador")
    func buildsTheDownloadAddress() {
        let url = ChromeStore.download(id)
        #expect(url.host() == "clients2.google.com")
        #expect(url.absoluteString.contains("id%3D\(id)%26uc"))
        #expect(url.absoluteString.contains("acceptformat=crx3"))
    }

    @Test("del paquete de la tienda se saca el zip que lleva dentro, saltando su cabecera firmada")
    func unwrapsThePackage() {
        let zip = Data("PK\u{3}\u{4}contenido".utf8)
        let header = Data([1, 2, 3, 4, 5])
        let package = Data("Cr24".utf8) + Data([3, 0, 0, 0]) + Data([5, 0, 0, 0]) + header + zip
        #expect(ChromeStore.archive(in: package) == zip)
    }

    @Test("lo que no es un paquete de la tienda se rechaza en vez de descomprimirse a ciegas")
    func rejectsWhatIsNotAPackage() {
        #expect(ChromeStore.archive(in: Data("<html>no encontrado</html>".utf8)) == nil)
        #expect(ChromeStore.archive(in: Data("Cr24".utf8) + Data([3, 0, 0, 0]) + Data([200, 0, 0, 0]) + Data([1])) == nil)
        #expect(ChromeStore.archive(in: Data("Cr24".utf8) + Data([3, 0, 0, 0]) + Data([1, 0, 0, 0]) + Data([9]) + Data("no es zip".utf8)) == nil)
    }

    @Test("la tienda niega las extensiones que piden un Chrome más nuevo que el que se le dice, y 1Password pide el 140")
    func asksAsARecentChrome() throws {
        let query = try #require(ChromeStore.download(id).query(percentEncoded: false))
        let version = try #require(query.firstMatch(of: /prodversion=(\d+)/).flatMap { Int($0.1) })
        #expect(version >= 140)
        #expect(ExtensionShim.userAgentSuffix.contains("Chrome/\(version)."))
    }
}

@Suite("Una extensión se mantiene al día sin que nadie tenga que acordarse")
struct ExtensionUpdateTests {
    private let vault = "nngceckbapebfimnlniiiahkandclblb"
    private let blocker = "ddkjiahejlhfcafbddmgiahcphecmpfh"

    @Test("se pregunta de una vez por todas, con la versión que hay puesta")
    func checkNamesEveryExtension() {
        let url = ChromeStore.updateCheck([vault: "2026.1", blocker: "1.0"])
        #expect(url.host() == "clients2.google.com")
        #expect(url.query()?.contains("response=updatecheck") == true)
        #expect(url.query()?.hasSuffix("&x=id%3D\(blocker)%26v%3D1.0%26uc&x=id%3D\(vault)%26v%3D2026.1%26uc") == true)
    }

    @Test("solo cuenta una versión más nueva de algo instalado")
    func onlyNewerVersionsCount() {
        let answer = """
        <?xml version="1.0" encoding="UTF-8"?><gupdate xmlns="http://www.google.com/update2/response" protocol="2.0">
        <app appid="\(blocker)" status="ok"><updatecheck codebase="https://a/b.crx" status="ok" version="2026.10"/></app>
        <app appid="\(vault)" status="ok"><updatecheck status="noupdate"/></app>
        <app appid="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa" status="ok"><updatecheck status="ok" version="9"/></app></gupdate>
        """
        #expect(ChromeStore.updates(in: Data(answer.utf8), for: [blocker: "2026.9", vault: "1"]) == [blocker: "2026.10"])
        #expect(ChromeStore.updates(in: Data(answer.utf8), for: [blocker: "2026.10"]).isEmpty)
        #expect(ChromeStore.updates(in: Data("no es xml".utf8), for: [blocker: "1"]).isEmpty)
    }

    @Test("las versiones se comparan por números: 1.10 es más nueva que 1.9 y 1.0 es la misma que 1", arguments: [
        ("1.10", "1.9", true), ("1.9", "1.10", false), ("1.0", "1", false), ("2", "1.9.9", true), ("1.0.1", "1", true),
    ])
    func versionsCompareByNumber(new: String, old: String, newer: Bool) {
        #expect(ChromeStore.isNewer(new, than: old) == newer)
    }
}
