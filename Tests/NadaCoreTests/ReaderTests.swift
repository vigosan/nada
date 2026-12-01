import Foundation
import Testing
import WebKit
@testable import NadaCore

@MainActor
@Suite("El modo lectura deja solo el artículo y devuelve la página intacta", .serialized)
struct ReaderTests {
    static let paragraph = "Nada es un navegador para Mac que enseña la página y nada más. No tiene barra de direcciones ni botones, y todo se hace desde el teclado empezando por la paleta de órdenes. Este párrafo existe para que el artículo de prueba tenga texto suficiente, como lo tendría una noticia o la entrada de un blog que alguien quiere leer con calma."

    static let article = """
    <header><nav><a href='/'>Inicio</a> <a href='/blog'>Blog</a> <a href='/contacto'>Contacto</a></nav></header>
    <aside><a href='/anuncio'>Anuncio</a></aside>
    <article><h1>Cómo leer sin distracciones en la web</h1><p class='byline'>Por Ana Pérez</p>
    \((0..<8).map { "<p>\(paragraph) Párrafo \($0) con <a href='#nota\($0)'>una nota</a>.</p>" }.joined())
    </article>
    """

    func page(_ body: String, scripts: [String] = []) async throws -> WKWebView {
        let configuration = WKWebViewConfiguration()
        for source in scripts {
            configuration.userContentController.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 600), configuration: configuration)
        let window = NSWindow(contentRect: webView.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = webView
        webView.loadHTMLString("<!doctype html><title>Cómo leer sin distracciones en la web | Blog</title><body style='margin:0'>\(body)</body>", baseURL: URL(string: "https://example.com/blog/leer")!)
        while webView.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        return webView
    }

    func evaluate<Value>(_ script: String, in webView: WKWebView) async throws -> Value? {
        try await webView.callAsyncJavaScript(script, contentWorld: .page) as? Value
    }

    @Test("Readability encuentra el artículo de una página de blog con menú y anuncios alrededor")
    func readabilityParsesAnArticle() async throws {
        let webView = try await page(Self.article)
        let title: String? = try await evaluate(
            ReadabilityScript.source + "\nreturn new Readability(document.cloneNode(true)).parse().title;",
            in: webView
        )
        #expect(title == "Cómo leer sin distracciones en la web")
    }
}
