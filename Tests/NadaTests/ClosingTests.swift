import AppKit
import NadaCore
import Testing
import WebKit
@testable import Nada

@Suite("Cerrar no se lleva por delante algo a medio escribir", .serialized)
@MainActor
struct ClosingTests {
    private let guarded = "<input id=a><script>onbeforeunload = (event) => { event.preventDefault(); return 'x' }</script>"
    private let write = "a.focus(); document.execCommand('insertText', false, 'hola'); 0"

    private func texts(_ view: NSView?) -> [String] {
        guard let view else { return [] }
        return ((view as? NSTextField).map { [$0.stringValue] } ?? []) + view.subviews.flatMap(texts)
    }

    private func asks(_ lab: Lab) -> Bool {
        texts(lab.browser.window.attachedSheet?.contentView).contains(Strings.unsavedChanges[appLanguage])
    }

    private func press(_ lab: Lab, _ button: Int) throws {
        func buttons(_ view: NSView) -> [NSButton] { ((view as? NSButton).map { [$0] } ?? []) + view.subviews.flatMap(buttons) }
        let sheet = try #require(lab.browser.window.attachedSheet?.contentView)
        try #require(buttons(sheet).first { $0.tag == NSApplication.ModalResponse.alertFirstButtonReturn.rawValue + button }).performClick(nil)
    }

    private func labWithTwoTabs(_ html: String) async throws -> (Lab, WKWebView) {
        let lab = Lab()
        lab.browser.run(.newTab)
        try await lab.show(html)
        return (lab, lab.page)
    }

    @Test("una página normal se cierra al instante, sin preguntar")
    func ordinaryPagesCloseAtOnce() async throws {
        let (lab, page) = try await labWithTwoTabs("hola")
        lab.browser.run(.closeTab)
        #expect(lab.browser.pane(for: page) == nil)
    }

    @Test("con algo sin guardar pregunta: quedarse lo conserva, salir cierra")
    func unsavedWorkIsAskedAbout() async throws {
        let (lab, page) = try await labWithTwoTabs(guarded)
        _ = try await page.evaluateJavaScript(write)
        lab.browser.run(.closeTab)
        try await lab.until("pregunta") { asks(lab) }
        try press(lab, 1)
        try await lab.until("se quita la pregunta") { lab.browser.window.attachedSheet == nil }
        try await Task.sleep(for: .milliseconds(1300))
        #expect(lab.browser.pane(for: page) != nil)
        #expect(try await page.evaluateJavaScript("a.value") as? String == "hola")
        lab.browser.run(.closeTab)
        try await lab.until("vuelve a preguntar") { asks(lab) }
        try press(lab, 0)
        try await lab.until("se cierra") { lab.browser.pane(for: page) == nil }
    }

    @Test("tardar en contestar no cierra la pestaña")
    func waitingForAnAnswerKeepsTheTab() async throws {
        let (lab, page) = try await labWithTwoTabs(guarded)
        _ = try await page.evaluateJavaScript(write)
        lab.browser.run(.closeTab)
        try await lab.until("pregunta") { asks(lab) }
        try await Task.sleep(for: .milliseconds(1300))
        #expect(lab.browser.pane(for: page) != nil)
    }

    @Test("si un enlace falla, la página con algo escrito se queda y el fallo se cuenta aparte")
    func failedLinksDoNotReplaceUnsavedWork() async throws {
        var opened: Lab?
        let lab = Lab(modules: [PageEditsModule { opened?.browser.edited($0) }])
        opened = lab
        try await lab.show("<input id=a>")
        _ = try await lab.page.evaluateJavaScript(write)
        try await lab.until("Nada se entera de lo escrito") { lab.browser.focusedPane?.hasEdits == true }
        _ = try await lab.page.evaluateJavaScript("setTimeout(() => location.href = 'https://otro.invalid/', 0); 0")
        try await lab.until("lo cuenta") { lab.browser.notice != nil }
        #expect(lab.browser.focusedPane?.failedURL == nil)
        #expect(lab.browser.focusedPane?.address?.host() == "sitio.example")
        #expect(try await lab.page.evaluateJavaScript("a.value") as? String == "hola")
        opened = nil
    }

    @Test("una página bloqueada no puede impedir que se cierre")
    func hungPagesStillClose() async throws {
        let (lab, page) = try await labWithTwoTabs(guarded)
        page.evaluateJavaScript(write + "; const end = Date.now() + 4000; while (Date.now() < end); 0") { _, _ in }
        try await Task.sleep(for: .milliseconds(200))
        let start = ContinuousClock.now
        lab.browser.run(.closeTab)
        try await lab.until("se cierra") { lab.browser.pane(for: page) == nil }
        #expect(ContinuousClock.now - start < .seconds(2))
    }

    @Test("seguir un enlace con algo sin guardar también pregunta, y quedarse deja la pestaña como estaba")
    func leavingThePageAsksToo() async throws {
        let (lab, page) = try await labWithTwoTabs(guarded)
        _ = try await page.evaluateJavaScript(write + "; setTimeout(() => location.href = 'about:blank', 0); 0")
        try await lab.until("pregunta") { asks(lab) }
        try press(lab, 1)
        try await lab.until("se quita la pregunta") { lab.browser.window.attachedSheet == nil }
        try await lab.until("la pestaña vuelve a ser la de antes") {
            !page.isLoading && lab.browser.pane(for: page)?.address?.host() == "sitio.example"
        }
        #expect(try await page.evaluateJavaScript("a.value") as? String == "hola")
    }
}
