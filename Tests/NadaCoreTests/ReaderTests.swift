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

    func page(_ body: String, scripts: [String] = [], head: String = "") async throws -> WKWebView {
        let configuration = WKWebViewConfiguration()
        for source in scripts {
            configuration.userContentController.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true))
        }
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 600), configuration: configuration)
        let window = NSWindow(contentRect: webView.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = webView
        webView.loadHTMLString("<!doctype html><title>Cómo leer sin distracciones en la web | Blog</title>\(head)<body style='margin:0'>\(body)</body>", baseURL: URL(string: "https://example.com/blog/leer")!)
        while webView.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        return webView
    }

    func evaluate<Value>(_ script: String, in webView: WKWebView) async throws -> Value? {
        try await webView.callAsyncJavaScript(script, contentWorld: .page) as? Value
    }

    @Test("el artículo se ve con su letra y sus márgenes también en una web que prohíbe los estilos ajenos")
    func staysStyledUnderAStrictPolicy() async throws {
        let policy = "<meta http-equiv='Content-Security-Policy' content=\"default-src 'none'\">"
        let webView = try await page(Self.article, head: policy)
        #expect(try await toggle(webView) == "on")
        let size: String? = try await evaluate("return getComputedStyle(document.querySelector('#nada-reader').shadowRoot.querySelector('article')).fontSize", in: webView)
        #expect(size == "19px")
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

    func toggle(_ webView: WKWebView, font: String? = nil) async throws -> String? {
        try await evaluate(
            "return " + Reader.toggle(background: "#101010", foreground: "#eeeeee", accent: "#3399ff", fontFamily: font, notice: "Sin artículo"),
            in: webView
        )
    }

    func shadowText(_ webView: WKWebView, _ expression: String) async throws -> String? {
        try await evaluate("const root = document.getElementById('nada-reader')?.shadowRoot; return root ? String(\(expression)) : null;", in: webView)
    }

    @Test("enseña el título y los párrafos del artículo encima de la página, sin tocar la página")
    func articleIsShownInAColumn() async throws {
        let webView = try await page(Self.article)
        let before: String? = try await evaluate("return document.body.innerHTML", in: webView)
        #expect(try await toggle(webView) == "on")
        #expect(try await shadowText(webView, "root.querySelector('h1').textContent") == "Cómo leer sin distracciones en la web")
        let paragraphs = try await shadowText(webView, "root.querySelectorAll('p').length")
        #expect(Int(paragraphs ?? "") ?? 0 >= 8)
        let after: String? = try await evaluate(
            "const copy = document.body.cloneNode(true); copy.querySelector('#nada-reader')?.remove(); return copy.innerHTML",
            in: webView
        )
        #expect(after == before)
    }

    @Test("al salir la página queda donde estaba: mismo desplazamiento y sin el bloqueo de scroll")
    func leavingRestoresThePage() async throws {
        let webView = try await page(Self.article + "<div style='height:3000px'></div>")
        let _: Any? = try await evaluate("scrollTo(0, 400); return null", in: webView)
        #expect(try await toggle(webView) == "on")
        #expect(try await toggle(webView) == "off")
        #expect(try await evaluate("return !!document.getElementById('nada-reader')", in: webView) == false)
        #expect(try await evaluate("return scrollY", in: webView) == 400.0)
        #expect(try await evaluate("return document.documentElement.style.overflow", in: webView) == "")

        #expect(try await toggle(webView) == "on")
        let _: Any? = try await evaluate("document.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); return null", in: webView)
        #expect(try await evaluate("return !!document.getElementById('nada-reader')", in: webView) == false)
        #expect(try await evaluate("return scrollY", in: webView) == 400.0)
    }

    @Test("lo que trae el artículo no puede ejecutar nada ni enviar formularios")
    func articleIsSanitised() async throws {
        let hostile = Self.article.replacingOccurrences(of: "</article>", with: """
        <p>\(Self.paragraph)<script>window.ran = 1</script><iframe src='https://example.org'></iframe>
        <img src='x.png' onerror='window.ran = 2'><a href='javascript:window.ran=3'>pulsa</a></p>
        <form action='/enviar'><input name='q'></form></article>
        """)
        let webView = try await page(hostile)
        #expect(try await toggle(webView) == "on")
        let left = try await shadowText(webView, "root.querySelectorAll('script, iframe, object, embed, form').length")
        #expect(left == "0")
        let handlers = try await shadowText(webView, "[...root.querySelectorAll('*')].filter((el) => [...el.attributes].some((a) => /^on/i.test(a.name))).length")
        #expect(handlers == "0")
        let scripted = try await shadowText(webView, "[...root.querySelectorAll('[href], [src]')].filter((el) => /^\\s*javascript:/i.test(el.getAttribute('href') || el.getAttribute('src'))).length")
        #expect(scripted == "0")
    }

    @Test("en una página sin artículo no tapa nada y avisa de por qué no pasa nada")
    func nonArticleShowsNotice() async throws {
        let webView = try await page("<p>Hola</p>")
        #expect(try await toggle(webView) == "none")
        #expect(try await evaluate("return !!document.getElementById('nada-reader')", in: webView) == false)
        #expect(try await evaluate("return document.getElementById('nada-reader-notice')?.shadowRoot?.textContent ?? ''", in: webView) == "Sin artículo")
    }

    @Test("usa los colores del tema y la fuente del config, y la del sistema si no hay ninguna")
    func usesTheGivenLook() async throws {
        let webView = try await page(Self.article)
        #expect(try await toggle(webView, font: "MonoLisa") == "on")
        let style = try await shadowText(webView, "[...root.adoptedStyleSheets[0].cssRules].map((rule) => rule.cssText).join()") ?? ""
        #expect(style.contains("rgb(16, 16, 16)") && style.contains("rgb(238, 238, 238)") && style.contains("rgb(51, 153, 255)"))
        #expect(style.contains("MonoLisa"))
        let fresh = try await page(Self.article)
        #expect(try await toggle(fresh) == "on")
        let system = try await shadowText(fresh, "[...root.adoptedStyleSheets[0].cssRules].map((rule) => rule.cssText).join()") ?? ""
        #expect(system.contains("system-ui") && !system.contains("MonoLisa"))
    }

    func press(_ key: String, in webView: WKWebView) async throws {
        try await Keyboard.type([key], in: webView)
    }

    func hintCount(_ webView: WKWebView) async throws -> Int {
        let count: Double? = try await evaluate(
            "return document.getElementById('nada-hints')?.shadowRoot.querySelectorAll('span').length ?? 0",
            in: webView
        )
        return Int(count ?? 0)
    }

    @Test("f etiqueta los enlaces del artículo, no los de la página que queda tapada")
    func hintsTargetTheReader() async throws {
        let webView = try await page(Self.article, scripts: [VimKeys.script])
        #expect(try await toggle(webView) == "on")
        try await press("f", in: webView)
        let visible: Double? = try await evaluate(
            "return [...document.getElementById('nada-reader').shadowRoot.querySelectorAll('a[href]')].filter((a) => { const r = a.getBoundingClientRect(); return r.bottom > 0 && r.top < innerHeight; }).length",
            in: webView
        )
        #expect(Int(visible ?? 0) > 0)
        #expect(try await hintCount(webView) == Int(visible ?? -1))
    }

    @Test("j desplaza el artículo, que es lo que se está leyendo")
    func vimScrollsTheReader() async throws {
        let webView = try await page(Self.article + "<div style='height:3000px'></div>", scripts: [VimKeys.script])
        #expect(try await toggle(webView) == "on")
        try await press("j", in: webView)
        var top: Double = 0
        for _ in 0..<40 where top == 0 {
            top = try await evaluate("return document.getElementById('nada-reader').scrollTop", in: webView) ?? 0
            if top == 0 { try await Task.sleep(for: .milliseconds(50)) }
        }
        #expect(top > 0)
        #expect(try await evaluate("return scrollY", in: webView) == 0.0)
    }

    @Test("esc con las etiquetas a la vista solo quita las etiquetas y deja el modo lectura")
    func escapeWithHintsKeepsReader() async throws {
        let webView = try await page(Self.article, scripts: [VimKeys.script])
        #expect(try await toggle(webView) == "on")
        try await press("f", in: webView)
        #expect(try await hintCount(webView) > 0)
        try await press("Escape", in: webView)
        #expect(try await hintCount(webView) == 0)
        #expect(try await evaluate("return !!document.getElementById('nada-reader')", in: webView) == true)
    }

    @Test("con el cursor en un campo de la página, las teclas mueven el artículo y no escriben en lo que no se ve")
    func keysDoNotReachTheCoveredPage() async throws {
        let webView = try await page("<input id='q' autofocus>" + Self.article + "<div style='height:3000px'></div>", scripts: [VimKeys.script])
        let _: Any? = try await evaluate("document.getElementById('q').focus(); return null", in: webView)
        #expect(try await toggle(webView) == "on")
        try await press("j", in: webView)
        var top: Double = 0
        for _ in 0..<40 where top == 0 {
            top = try await evaluate("return document.getElementById('nada-reader').scrollTop", in: webView) ?? 0
            if top == 0 { try await Task.sleep(for: .milliseconds(50)) }
        }
        #expect(top > 0)
        #expect(try await evaluate("return document.getElementById('q').value", in: webView) == "")
        #expect(try await toggle(webView) == "off")
        #expect(try await evaluate("return document.body.inert", in: webView) == false)
    }

    @Test("la capa queda por encima de los avisos y chats que las páginas ponen en lo más alto")
    func readerSitsAboveEverything() async throws {
        let webView = try await page(Self.article + "<div style='position:fixed;inset:0;z-index:2147483647'>chat</div>")
        #expect(try await toggle(webView) == "on")
        let top: String? = try await evaluate("return getComputedStyle(document.getElementById('nada-reader')).zIndex", in: webView)
        #expect(top == "2147483647")
    }

    @Test("el esc que cierra el modo lectura no le llega también a la página")
    func escapeStaysWithTheReader() async throws {
        let webView = try await page(Self.article + "<script>window.escapes = 0; document.addEventListener('keydown', (e) => { if (e.key === 'Escape') window.escapes++; });</script>")
        #expect(try await toggle(webView) == "on")
        let _: Any? = try await evaluate("document.body.dispatchEvent(new KeyboardEvent('keydown', { key: 'Escape', bubbles: true })); return null", in: webView)
        #expect(try await evaluate("return !!document.getElementById('nada-reader')", in: webView) == false)
        #expect(try await evaluate("return window.escapes", in: webView) == 0.0)
    }
}
