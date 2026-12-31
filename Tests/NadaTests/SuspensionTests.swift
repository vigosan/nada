import AppKit
import NadaCore
import Testing
import WebKit
@testable import Nada

@Suite("Una pestaña olvidada durante horas deja de gastar memoria sin perder nada de la persona", .serialized)
@MainActor
struct SuspensionTests {
    private let hours = 7 * 3600.0

    private func labWithBackgroundPage(_ html: String, modules: [BrowserModule] = []) async throws -> (Lab, Pane) {
        let lab = Lab(modules: modules)
        try await lab.show(html)
        let pane = try #require(lab.browser.focusedPane)
        lab.browser.run(.newTab)
        return (lab, pane)
    }

    private func suspends(_ lab: Lab, _ pane: Pane, after time: TimeInterval) -> Bool {
        lab.browser.suspendIdlePanes(at: pane.lastSeen + time)
        return !lab.browser.panesInOrder.contains { $0 === pane }
    }

    @Test("se descarga pasadas las horas acordadas, conserva título y dirección, y vuelve al elegirla")
    func idleTabIsUnloadedAndComesBack() async throws {
        let (lab, pane) = try await labWithBackgroundPage("uno")
        #expect(!suspends(lab, pane, after: 3600))
        #expect(suspends(lab, pane, after: hours))
        let resting = lab.browser.panesInOrder[0]
        #expect(resting.title == "Prueba")
        #expect(resting.pending?.url.absoluteString == "https://sitio.example/")
        #expect(lab.browser.session?.tabs.first?.url.absoluteString == "https://sitio.example/")
        lab.browser.run(.selectTab(0))
        #expect(resting.pending == nil)
    }

    @Test("la memoria se libera de verdad: la página anterior desaparece")
    func suspendedPageIsReleased() async throws {
        let lab = Lab()
        weak var old: WKWebView?
        try await lab.show("uno")
        old = lab.page
        lab.browser.run(.newTab)
        lab.browser.suspendIdlePanes(at: ProcessInfo.processInfo.systemUptime + hours)
        try await lab.until("la página se libera") { old == nil }
    }

    @Test("la que se está viendo nunca se descarga, y el tiempo cuenta desde que se deja de ver")
    func visibleTabStays() async throws {
        let lab = Lab()
        try await lab.show("uno")
        let pane = try #require(lab.browser.focusedPane)
        let later = pane.lastSeen + hours
        lab.browser.suspendIdlePanes(at: later)
        #expect(lab.browser.focusedPane === pane)
        lab.browser.run(.newTab)
        lab.browser.suspendIdlePanes(at: later + 60)
        #expect(lab.browser.panesInOrder.contains { $0 === pane })
    }

    @Test("la que suena, pregunta o falló se queda como está")
    func busyTabsStay() async throws {
        let (lab, pane) = try await labWithBackgroundPage("uno")
        pane.hasMedia = true
        #expect(!suspends(lab, pane, after: hours))
        pane.hasMedia = false
        pane.failedURL = URL(string: "https://sitio.example/")
        #expect(!suspends(lab, pane, after: hours))
    }

    @Test("lo escrito a mano y sin enviar no se pierde, tampoco dentro de un marco", arguments: [
        ("<input id=a>", "document.querySelector('#a')"),
        ("<div id=a contenteditable>x</div>", "document.querySelector('#a')"),
        ("<iframe srcdoc='<input id=a>'></iframe>", "document.querySelector('iframe').contentDocument.querySelector('#a')"),
    ])
    func typedTextIsKept(html: String, field: String) async throws {
        var lab: Lab?
        let edits = PageEditsModule { lab?.browser.edited($0) }
        let built = try await labWithBackgroundPage(html, modules: [edits])
        lab = built.0
        let script = "const el = \(field); el.focus(); el.ownerDocument.execCommand('insertText', false, 'hola')"
        _ = try await built.1.webView.evaluateJavaScript(script)
        try await built.0.until("Nada se entera de lo escrito") { built.1.hasEdits }
        #expect(!suspends(built.0, built.1, after: hours))
    }

    @Test("lo que rellena la propia página no cuenta como escrito por la persona")
    func scriptedChangesDoNotCount() async throws {
        var lab: Lab?
        let edits = PageEditsModule { lab?.browser.edited($0) }
        let built = try await labWithBackgroundPage("<input id=a>", modules: [edits])
        lab = built.0
        _ = try await built.1.webView.evaluateJavaScript("a.value = 'x'; a.dispatchEvent(new Event('input', { bubbles: true })); 0")
        try await Task.sleep(for: .milliseconds(200))
        #expect(!built.1.hasEdits)
        #expect(suspends(built.0, built.1, after: hours))
    }
}
