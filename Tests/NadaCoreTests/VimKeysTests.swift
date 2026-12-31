import Foundation
import Testing
import WebKit
@testable import NadaCore

@MainActor
@Suite("Las teclas vim mueven la página y pulsan enlaces sin tocar el ratón", .serialized)
struct VimKeysTests {
    private let links = (0..<30).map { "<a href='#l\($0)' onclick='window.clicked=\($0)' style='display:block;height:20px'>enlace \($0)</a>" }.joined()

    private final class Messages: NSObject, WKScriptMessageHandler {
        var received: [String] = []

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            (message.body as? String).map { received.append($0) }
        }
    }

    private let messages = Messages()
    private let hintMessages = Messages()

    private func page(_ body: String, except sites: [String] = [], head: String = "", world: WKContentWorld = .page) async throws -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(messages, contentWorld: world, name: VimKeys.openInPaneMessage)
        configuration.userContentController.add(hintMessages, contentWorld: world, name: VimKeys.hintsMessage)
        configuration.userContentController.addUserScript(
            WKUserScript(source: VimKeys.script(except: sites), injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: world)
        )
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 600), configuration: configuration)
        let window = NSWindow(contentRect: webView.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.contentView = webView
        webView.loadHTMLString("<head>\(head)</head><body style='margin:0'>\(body)</body>", baseURL: URL(string: "https://example.com/"))
        while webView.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        return webView
    }

    private func press(_ keys: String..., in webView: WKWebView) async throws {
        for key in keys { try await Keyboard.type([key], in: webView) }
    }

    private func pressTogether(_ keys: String..., in webView: WKWebView) async throws {
        try await Keyboard.type(keys, in: webView)
    }

    private func settledScroll(of webView: WKWebView, until done: (Double) -> Bool) async throws -> Double {
        var value: Double = try #require(await evaluate("scrollY", in: webView))
        for _ in 0..<40 where !done(value) {
            try await Task.sleep(for: .milliseconds(50))
            value = try #require(await evaluate("scrollY", in: webView))
        }
        return value
    }

    private func evaluate<Value>(_ script: String, in webView: WKWebView) async throws -> Value? {
        try await webView.callAsyncJavaScript("return \(script)", contentWorld: .page) as? Value
    }

    @Test("en un sitio exceptuado las teclas son de la página, y se pueden devolver sin recargarla")
    func exceptedSitesKeepTheirKeys() async throws {
        let webView = try await page(links + "<div style='height:5000px'></div><script>keys = []; addEventListener('keydown', e => keys.push(e.key))</script>", except: ["example.com"])
        try await press("j", "f", in: webView)
        #expect(try await evaluate("keys.join('')", in: webView) == "jf")
        #expect(try await evaluate("document.querySelector('#nada-hints') === null", in: webView) == true)
        _ = try await webView.evaluateJavaScript(VimKeys.setEnabled(true))
        try await press("f", in: webView)
        #expect(try await evaluate("document.querySelector('#nada-hints') !== null", in: webView) == true)
    }

    @Test("las etiquetas se ven igual en una web que prohíbe los estilos ajenos", arguments: [false, true])
    func hintsSurviveAStrictPolicy(isolated: Bool) async throws {
        let policy = "<meta http-equiv='Content-Security-Policy' content=\"default-src 'none'\">"
        let webView = try await page(links, head: policy, world: isolated ? .defaultClient : .page)
        try await press("f", in: webView)
        let position: String? = try await evaluate("getComputedStyle(document.querySelector('#nada-hints').shadowRoot.querySelector('span')).position", in: webView)
        #expect(position == "fixed")
    }

    @Test("una página no puede pulsar las teclas por su cuenta: así abría paneles y pestañas sin que nadie tocara el teclado")
    func pagesCannotFakeKeys() async throws {
        let webView = try await page(links)
        _ = try await webView.callAsyncJavaScript(
            "document.body.dispatchEvent(new KeyboardEvent('keydown', { key: 'v', bubbles: true, cancelable: true }))",
            contentWorld: .page
        )
        #expect(try await evaluate("!!document.getElementById('nada-hints')", in: webView) == false)
    }

    @Test("j y k bajan y suben, G va al final y gg vuelve al principio")
    func scrolling() async throws {
        let webView = try await page("<div style='height:5000px'></div>")
        try await press("j", in: webView)
        let afterJ = try await settledScroll(of: webView) { $0 > 0 }
        #expect(afterJ > 0)
        try await press("k", in: webView)
        #expect(try await evaluate("scrollY", in: webView) == 0.0)
        try await press("G", in: webView)
        let bottom: Double = try #require(await evaluate("scrollY", in: webView))
        #expect(bottom > 4000)
        try await pressTogether("g", "g", in: webView)
        #expect(try await settledScroll(of: webView) { $0 == 0 } == 0)
    }

    @Test("mientras se escribe en un campo las teclas escriben y la página no se mueve")
    func typingIsLeftAlone() async throws {
        let webView = try await page("<input id='field'><div style='height:5000px'></div>")
        _ = try await webView.callAsyncJavaScript("document.getElementById('field').focus()", contentWorld: .page)
        try await press("j", "f", in: webView)
        #expect(try await evaluate("scrollY", in: webView) == 0.0)
        #expect(try await evaluate("!!document.getElementById('nada-hints')", in: webView) == false)
    }

    @Test("f etiqueta cada enlace visible con letras únicas de igual longitud, así ninguna es el principio de otra")
    func hintsAreUnambiguous() async throws {
        let webView = try await page(links + "<a href='#lejos' style='position:absolute;top:3000px'>fuera de la vista</a>")
        try await press("f", in: webView)
        let labels: [String] = try #require(await evaluate(
            "[...document.getElementById('nada-hints').shadowRoot.querySelectorAll('span')].map((tag) => tag.textContent)",
            in: webView
        ))
        #expect(labels.count == 30)
        #expect(Set(labels).count == 30)
        #expect(Set(labels.map(\.count)) == [2])
    }

    @Test("ninguna etiqueta usa la f, porque la f está reservada para quitar las etiquetas")
    func hintsNeverUseTheToggleKey() async throws {
        let many = (0..<200).map { "<a href='#m\($0)' style='display:inline-block;width:20px;height:20px'>·</a>" }.joined()
        let webView = try await page(many)
        try await press("f", in: webView)
        let labels: [String] = try #require(await evaluate(
            "[...document.getElementById('nada-hints').shadowRoot.querySelectorAll('span')].map((tag) => tag.textContent)",
            in: webView
        ))
        #expect(labels.count == 200)
        #expect(!labels.contains { $0.contains("f") })
    }

    @Test("f con las etiquetas a la vista las quita sin pulsar ningún enlace, igual que las puso")
    func fTogglesHintsOff() async throws {
        let few = (0..<5).map { "<a href='#p\($0)' onclick='window.clicked=\($0)' style='display:block;height:20px'>enlace \($0)</a>" }.joined()
        for opener in ["f", "F"] {
            let webView = try await page(few)
            try await press(opener, "f", in: webView)
            #expect(try await evaluate("!!document.getElementById('nada-hints')", in: webView) == false)
            #expect(try await evaluate("window.clicked === undefined", in: webView) == true)
        }
    }

    @Test("las etiquetas de enlaces pegados no se pisan, porque una etiqueta tapada no se puede leer")
    func hintsDoNotOverlap() async throws {
        let crowded = (0..<12).map { "<a href='#c\($0)' style='display:inline-block;width:8px;height:8px'></a>" }.joined()
        let webView = try await page("<div style='white-space:nowrap'>\(crowded)</div>")
        try await press("f", in: webView)
        let overlaps: Double = try #require(await evaluate(
            """
            (() => {
              const rects = [...document.getElementById('nada-hints').shadowRoot.querySelectorAll('span')].map((tag) => tag.getBoundingClientRect());
              let count = 0;
              rects.forEach((a, i) => rects.slice(i + 1).forEach((b) => {
                if (a.left < b.right && b.left < a.right && a.top < b.bottom && b.top < a.bottom) count++;
              }));
              return count;
            })()
            """,
            in: webView
        ))
        #expect(overlaps == 0)
    }

    @Test("escribir una etiqueta pulsa ese enlace y quita las etiquetas")
    func typingALabelClicksItsLink() async throws {
        let webView = try await page(links)
        try await press("f", in: webView)
        let label: String = try #require(await evaluate(
            "document.getElementById('nada-hints').shadowRoot.querySelectorAll('span')[7].textContent",
            in: webView
        ))
        try await press(String(label.first!), String(label.last!), in: webView)
        #expect(try await evaluate("window.clicked", in: webView) == 7.0)
        #expect(try await evaluate("!!document.getElementById('nada-hints')", in: webView) == false)
    }

    @Test("v y una etiqueta abren el enlace en un panel al lado, para leerlo sin perder la página de la que viene")
    func vOpensTheLinkInAPane() async throws {
        let webView = try await page(links)
        try await press("v", in: webView)
        let label: String = try #require(await evaluate(
            "document.getElementById('nada-hints').shadowRoot.querySelectorAll('span')[7].textContent",
            in: webView
        ))
        try await press(String(label.first!), String(label.last!), in: webView)
        #expect(messages.received == ["https://example.com/#l7"])
        #expect(try await evaluate("window.clicked === undefined", in: webView) == true)
        #expect(try await evaluate("!!document.getElementById('nada-hints')", in: webView) == false)
    }

    @Test("escape cancela las etiquetas sin pulsar nada")
    func escapeCancelsHints() async throws {
        let webView = try await page(links)
        try await press("f", "Escape", in: webView)
        #expect(try await evaluate("!!document.getElementById('nada-hints')", in: webView) == false)
        #expect(try await evaluate("window.clicked === undefined", in: webView) == true)
    }

    @Test("un campo de texto elegido con su etiqueta recibe el foco para escribir en él")
    func hintFocusesTextFields() async throws {
        let webView = try await page("<input id='field'>")
        try await press("f", in: webView)
        let label: String = try #require(await evaluate(
            "document.getElementById('nada-hints').shadowRoot.querySelector('span').textContent",
            in: webView
        ))
        try await press(label, in: webView)
        #expect(try await evaluate("document.activeElement.id", in: webView) == "field")
    }

    @Test("avisa cuando salen las etiquetas, cuando se pulsa un enlace con ellas y cuando se cierran sin elegir")
    func hintsReportWhatHappens() async throws {
        let webView = try await page(links)
        try await press("f", in: webView)
        #expect(hintMessages.received == ["shown"])
        let label: String = try #require(await evaluate(
            "document.getElementById('nada-hints').shadowRoot.querySelectorAll('span')[3].textContent",
            in: webView
        ))
        try await press(contentsOf: label, in: webView)
        #expect(hintMessages.received == ["shown", "used"])

        hintMessages.received = []
        let other = try await page(links)
        try await press("f", "f", in: other)
        #expect(hintMessages.received == ["shown", "hidden"])
    }

    @Test("la guía puede quitar las etiquetas desde fuera sin dejar el teclado atrapado")
    func hintsCanBeHiddenFromOutside() async throws {
        let webView = try await page("<div style='height:5000px'>" + links + "</div>")
        try await press("f", in: webView)
        _ = try await webView.callAsyncJavaScript(VimKeys.hideHints, contentWorld: .page)
        #expect(try await evaluate("!!document.getElementById('nada-hints')", in: webView) == false)
        try await press("j", in: webView)
        let scrolled: Double = try #require(await evaluate("scrollY", in: webView))
        #expect(scrolled > 0)
    }

    private func press(contentsOf text: String, in webView: WKWebView) async throws {
        for character in text {
            try await press(String(character), in: webView)
        }
    }

    @Test("en una página densa las etiquetas salen enseguida y ninguna tapa a otra")
    func denseHintsAreFastAndApart() async throws {
        let dense = (0..<1500).map { "<a href='#\($0)' style='display:inline-block;width:12px;height:12px;overflow:hidden'>x</a>" }.joined()
        let webView = try await page("<div style='line-height:12px;font-size:10px'>\(dense)</div>")
        _ = try await webView.evaluateJavaScript("const find = document.querySelectorAll.bind(document); document.querySelectorAll = (what) => { window.started = performance.now(); return find(what); }; new MutationObserver(() => window.took = performance.now() - window.started).observe(document.documentElement, { childList: true }); 0")
        try await press("f", in: webView)
        let count: Int = try #require(await evaluate("document.querySelector('#nada-hints').shadowRoot.querySelectorAll('span').length", in: webView))
        #expect(count > 1000)
        let overlapping: Int = try #require(await evaluate("""
        (() => {
          const boxes = [...document.querySelector('#nada-hints').shadowRoot.querySelectorAll('span')].map((tag) => tag.getBoundingClientRect());
          return boxes.filter((a, i) => boxes.some((b, j) => j < i && a.left < b.right - 0.5 && b.left < a.right - 0.5 && a.top < b.bottom - 0.5 && b.top < a.bottom - 0.5)).length;
        })()
        """, in: webView))
        #expect(overlapping == 0)
        let took: Double = try #require(await evaluate("window.took", in: webView))
        #expect(took < 150)
    }
}
