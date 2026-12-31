import Foundation
import Testing
@testable import NadaCore

@Suite("Lo que una página necesita del navegador cuando algo no va bien")
struct PagesTests {
    @Test("un fallo de carga dice qué sitio falló y por qué, y ofrece reintentar")
    func errorPageExplainsTheFailure() {
        let html = ErrorPage.html(url: URL(string: "https://example.invalid/pagina")!, reason: "No se encuentra el servidor.", language: .es, colors: .fallback)
        #expect(html.contains("example.invalid"))
        #expect(html.contains("No se encuentra el servidor."))
        #expect(html.contains("href=\"https://example.invalid/pagina\""))
    }

    @Test("el texto del error no puede colar HTML en la página de aviso")
    func errorPageEscapesItsText() {
        let html = ErrorPage.html(url: URL(string: "https://example.com/?a=%22%3E%3Cb%3E")!, reason: "<script>alert(1)</script>", language: .es, colors: .fallback)
        #expect(!html.contains("<script>alert(1)</script>"))
        #expect(html.contains("&lt;script&gt;"))
    }

    @Test("la página de error viste el tema elegido: con uno claro no deslumbra al revés")
    func errorPageFollowsTheTheme() throws {
        let light = try #require(ThemeColors(ghostty: "background = #ffffff\nforeground = #1f2328\npalette = 4=#0969da"))
        let html = ErrorPage.html(url: URL(string: "https://example.invalid/")!, reason: "x", language: .es, colors: light)
        #expect(html.contains("content=\"light\""))
        for color in ["#ffffff", "#1f2328", "#0969da"] { #expect(html.contains(color)) }
        #expect(!html.contains("#1b1c27"))
    }

    @Test("los puertos que WebKit no abre se reconocen antes de cargar, porque no avisa cuando se niega")
    func forbiddenPortsAreKnown() {
        for address in ["http://127.0.0.1:1/", "https://nas:22/", "http://nas:6000/"] { #expect(ForbiddenPort.stops(URL(string: address)!)) }
        for address in ["http://nas:8080/", "https://nada.vicent.io/", "http://localhost:3000/"] { #expect(!ForbiddenPort.stops(URL(string: address)!)) }
    }

    @Test("la página de error habla inglés a quien usa Nada en inglés, y sigue sin dejar pasar HTML de la dirección")
    func errorPageIsWrittenInEnglish() {
        let html = ErrorPage.html(url: URL(string: "https://example.invalid/?a=%3Cb%3E")!, reason: "<script>", language: .en, colors: .fallback)
        #expect(html.contains("<h1>Can't open example.invalid</h1>"))
        #expect(html.contains(">Retry</a>"))
        #expect(html.contains("lang=\"en\""))
        #expect(!html.contains("<script>"))
    }

    @Test("el permiso de cámara o micrófono se pregunta con una frase entera por idioma, no pegando trozos")
    func capturePermissionIsAskedAsAWholeSentence() {
        #expect(Strings.allowCapture(host: "meet.example", .camera)[.en] == "Allow meet.example to use the camera?")
        #expect(Strings.allowCapture(host: "meet.example", .microphone)[.es] == "¿Permitir que meet.example use el micrófono?")
        #expect(Strings.allowCapture(host: "meet.example", .cameraAndMicrophone)[.en] == "Allow meet.example to use the camera and microphone?")
        #expect(Strings.downloadsInProgress(1)[.en] == "A download is in progress")
        #expect(Strings.downloadsInProgress(3)[.es] == "Hay 3 descargas en curso")
    }

    @Test("un enlace pulsado con ⌘ o con el botón central se abre en otra pestaña; un clic normal sigue en la misma")
    func modifiedClicksOpenANewTab() {
        #expect(LinkClick.opensNewTab(command: true, button: 0))
        #expect(LinkClick.opensNewTab(command: false, button: 2))
        #expect(!LinkClick.opensNewTab(command: false, button: 0))
        #expect(!LinkClick.opensNewTab(command: false, button: 1))
    }

    @Test("una página de extensión que lleva a una web la pasa a una pestaña normal, porque WebKit no carga webs en las suyas y el botón de iniciar sesión de 1Password no hacía nada")
    func extensionPagesHandWebsToANormalPane() {
        let page = URL(string: "webkit-extension://8dc4ca03/app/app.html#/page/welcome")
        #expect(ExtensionPage.needsNormalPane(from: page, to: URL(string: "https://start.1password.com/signin/")))
        #expect(ExtensionPage.needsNormalPane(from: page, to: URL(string: "http://localhost:3000/")))
        #expect(!ExtensionPage.needsNormalPane(from: page, to: URL(string: "webkit-extension://8dc4ca03/popup/index.html")))
        #expect(!ExtensionPage.needsNormalPane(from: URL(string: "https://example.com/"), to: URL(string: "https://start.1password.com/")))
        #expect(!ExtensionPage.needsNormalPane(from: nil, to: URL(string: "https://example.com/")))
    }

    @Test("un sitio que pide usuario y contraseña se pregunta a la persona, un certificado se revisa, y lo demás lo resuelve el sistema")
    func challengesAreSortedByWhoAnswersThem() {
        #expect(Challenge(method: NSURLAuthenticationMethodHTTPBasic) == .credentials)
        #expect(Challenge(method: NSURLAuthenticationMethodHTTPDigest) == .credentials)
        #expect(Challenge(method: NSURLAuthenticationMethodNTLM) == .credentials)
        #expect(Challenge(method: NSURLAuthenticationMethodServerTrust) == .trust)
        #expect(Challenge(method: NSURLAuthenticationMethodClientCertificate) == .system)
    }

    @Test("una descarga nunca pisa un archivo que ya existe: se numera")
    func downloadsGetAFreeName() {
        let taken: Set<String> = ["informe.pdf", "informe 2.pdf", "datos"]
        #expect(Downloads.freeName(for: "nuevo.pdf") { taken.contains($0) } == "nuevo.pdf")
        #expect(Downloads.freeName(for: "informe.pdf") { taken.contains($0) } == "informe 3.pdf")
        #expect(Downloads.freeName(for: "datos") { taken.contains($0) } == "datos 2")
    }

    @Test("un nombre de descarga con rutas no puede escribir fuera de la carpeta de descargas")
    func downloadNamesCannotEscapeTheFolder() {
        #expect(Downloads.freeName(for: "../../.zshrc") { _ in false } == ".zshrc")
        #expect(Downloads.freeName(for: "") { _ in false } == "descarga")
    }

    @Test("la sesión recuerda las pestañas con página y cuál estaba activa, y olvida las vacías")
    func sessionKeepsOnlyRealPages() {
        let session = Session(
            pages: [
                SessionPage(url: URL(string: "https://a.example/")!, title: "A"),
                nil,
                SessionPage(url: URL(string: "https://b.example/")!, title: "B"),
            ],
            active: 2
        )
        #expect(session.tabs.map(\.title) == ["A", "B"])
        #expect(session.active == 1)
        #expect(Session(pages: [nil, nil], active: 1).tabs.isEmpty)
    }

    @Test("cada pestaña vuelve con su atrás y adelante, y las cerradas se pueden seguir reabriendo tras reiniciar")
    func sessionKeepsNavigationAndClosedTabs() throws {
        let page = SessionPage(url: URL(string: "https://a.example/")!, title: "A", state: Data([1, 2, 3]))
        let closed = (1...30).map { URL(string: "https://cerrada.example/\($0)")! }
        let session = Session(pages: [page], active: 0, closed: closed)
        let restored = try JSONDecoder().decode(Session.self, from: JSONEncoder().encode(session))
        #expect(restored.tabs == [page])
        #expect(restored.closed == Array(closed.suffix(20)))
    }

    @Test("una sesión guardada por una versión anterior, sin esos datos, se sigue abriendo")
    func olderSessionsStillOpen() throws {
        let saved = Data(#"{"tabs":[{"url":"https://a.example/","title":"A"}],"active":0}"#.utf8)
        let session = try JSONDecoder().decode(Session.self, from: saved)
        #expect(session.tabs == [SessionPage(url: URL(string: "https://a.example/")!, title: "A")])
        #expect(session.closed.isEmpty)
    }

    @Test("una pestaña dividida vuelve con todos sus paneles y no solo con el que tenía el foco")
    func sessionKeepsSplitPanes() throws {
        var layout = PaneLayout()
        let second = layout.split(.horizontal)
        let other = SessionPage(url: URL(string: "https://otro.example/")!, title: "Otro")
        let page = SessionPage(
            url: URL(string: "https://a.example/")!,
            title: "A",
            split: SessionSplit(layout: layout, others: [0: other])
        )
        let restored = try JSONDecoder().decode(Session.self, from: JSONEncoder().encode(Session(pages: [page], active: 0)))
        #expect(restored.tabs.first?.split?.others == [0: other])
        #expect(restored.tabs.first?.split?.layout.focused == second)
    }

    @Test("un panel vacío no arrastra al resto: la pestaña vuelve con las páginas que sí tenía, aunque el foco estuviera en el vacío")
    func blankPanesDoNotLoseTheTab() throws {
        let pages = [0, 1].map { SessionPage(url: URL(string: "https://\($0).example/")!, title: "\($0)") }
        var layout = PaneLayout()
        let second = layout.split(.horizontal)
        let blank = layout.split(.vertical)
        #expect(layout.focused == blank)

        let kept = try #require(SessionPage(layout: layout, pages: [0: pages[0], second: pages[1]]))

        let split = try #require(kept.split)
        #expect(Set([kept.url] + split.others.values.map(\.url)) == Set(pages.map(\.url)))
        #expect(Set(split.layout.frames.keys) == [0, second])
        #expect(split.others[split.layout.focused] == nil)
        #expect(SessionPage(layout: layout, pages: [0: pages[0]]) == pages[0])
        #expect(SessionPage(layout: layout, pages: [:]) == nil)
    }

    @Test("la sesión guarda todas las ventanas y no solo una, y una sin pestañas no ocupa el sitio de la primera")
    func sessionKeepsEveryWindow() throws {
        let windows = ["a", "b"].map { Session(pages: [SessionPage(url: URL(string: "https://\($0).example/")!, title: $0)], active: 0) }
        let empty = Session(pages: [], active: 0)
        let session = try #require(Session(windows: [empty] + windows))
        let restored = try JSONDecoder().decode(Session.self, from: JSONEncoder().encode(session))
        #expect(restored.windows.map { $0.tabs.map(\.title) } == [["a"], ["b"]])
        #expect(restored.tabs.map(\.title) == ["a"])
        #expect(Session(windows: []) == nil)
        #expect(Session(windows: [Session(pages: [], active: 0, closed: windows.map { $0.tabs[0].url })])?.closed.count == 2)
    }

    @Test("continuar pese a un certificado inválido vale para ese certificado en ese puerto: si cambia, puede ser otro haciéndose pasar por el sitio")
    func trustIsTiedToTheCertificate() {
        var trusted = TrustedCertificates()
        trusted.trust(Data([1]), host: "nas.local", port: 443)
        #expect(trusted.trusts(Data([1]), host: "nas.local", port: 443))
        #expect(!trusted.trusts(Data([2]), host: "nas.local", port: 443))
        #expect(!trusted.trusts(Data([1]), host: "nas.local", port: 8443))
        #expect(!trusted.trusts(Data([1]), host: "otro.local", port: 443))
    }
}

@Suite("Lo que WebKit no sabe abrir es de otra app")
struct OutsideLinkTests {
    @Test("el correo, el teléfono y las reuniones salen del navegador", arguments: ["mailto:a@b.es", "tel:123", "zoommtg://zoom.us", "MAILTO:a@b.es"])
    func otherSchemesLeave(address: String) {
        #expect(OutsideLink.leavesBrowser(URL(string: address)))
    }

    @Test("las páginas y lo que las webs usan por dentro se quedan", arguments: [
        "https://a.es", "http://a.es", "about:blank", "data:text/html,a", "blob:https://a.es/1", "file:///a.html",
        "javascript:void(0)", "webkit-extension://a/b.html",
    ])
    func pagesStay(address: String) {
        #expect(!OutsideLink.leavesBrowser(URL(string: address)))
    }

    @Test("pulsar una dirección de correo abre el correo sin preguntar, pero una página no puede hacerlo sola")
    func mailOpensWithAGesture() {
        #expect(!OutsideLink.asks(URL(string: "mailto:a@b.es")!, byPerson: true))
        #expect(OutsideLink.asks(URL(string: "mailto:a@b.es")!, byPerson: false))
        #expect(OutsideLink.asks(URL(string: "zoommtg://zoom.us")!, byPerson: true))
    }
}
