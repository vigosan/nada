import AppKit
import NadaCore
import Testing
import WebKit
@testable import Nada

@MainActor
private final class Edits {
    weak var lab: Lab?
}

@Suite("Cerrar no se lleva por delante algo a medio escribir", .serialized)
@MainActor
struct ClosingTests {
    private let guarded = "<input id=a><script>onbeforeunload = (event) => { event.preventDefault(); return 'x' }</script>"
    private let willing = "<input id=a><script>onbeforeunload = () => {}</script>"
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

    private func labWithSomethingWritten(_ html: String) async throws -> (Lab, WKWebView) {
        let edits = Edits()
        let lab = Lab(modules: [PageEditsModule { edits.lab?.browser.edited($0) }])
        edits.lab = lab
        lab.browser.run(.newTab)
        try await lab.show(html)
        _ = try await lab.page.evaluateJavaScript(write)
        try await lab.until("Nada se entera de lo escrito") { lab.browser.focusedPane?.hasEdits == true }
        return (lab, lab.page)
    }

    private func hang(_ page: WKWebView, for milliseconds: Int) async throws {
        page.evaluateJavaScript("const end = Date.now() + \(milliseconds); while (Date.now() < end); 0") { _, _ in }
        try await Task.sleep(for: .milliseconds(200))
    }

    @Test("una página normal se cierra al instante, sin preguntar")
    func ordinaryPagesCloseAtOnce() async throws {
        let (lab, page) = try await labWithTwoTabs("hola")
        lab.browser.run(.closeTab)
        #expect(lab.browser.pane(for: page) == nil)
    }

    @Test("con algo sin guardar pregunta: quedarse lo conserva, salir cierra")
    func unsavedWorkIsAskedAbout() async throws {
        let (lab, page) = try await labWithSomethingWritten(guarded)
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
        let (lab, page) = try await labWithSomethingWritten(guarded)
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

    @Test("una página ocupada un momento contesta ella: si no pone pegas se cierra sin preguntar", arguments: [true, false])
    func brieflyBusyPagesAnswerThemselves(objects: Bool) async throws {
        let (lab, page) = try await labWithSomethingWritten(objects ? guarded : willing)
        lab.browser.patience = 60
        try await hang(page, for: 700)
        lab.browser.run(.closeTab)
        try await lab.until("contesta") { asks(lab) || lab.browser.pane(for: page) == nil }
        #expect(asks(lab) == objects)
        #expect((lab.browser.pane(for: page) != nil) == objects)
    }

    @Test("si la página no contesta pero hay algo escrito, pregunta Nada: salir cierra sin esperarla")
    func hungPagesWithEditsAsk() async throws {
        let (lab, page) = try await labWithSomethingWritten(guarded)
        try await hang(page, for: 4000)
        lab.browser.run(.closeTab)
        try await lab.until("pregunta") { asks(lab) }
        #expect(lab.browser.pane(for: page) != nil)
        try press(lab, 0)
        try await lab.until("se cierra") { lab.browser.pane(for: page) == nil }
    }

    @Test("quedarse vale aunque la página conteste tarde, y no se pregunta dos veces", arguments: [true, false])
    func stayingOutlivesALateAnswer(objects: Bool) async throws {
        let (lab, page) = try await labWithSomethingWritten(objects ? guarded : willing)
        lab.browser.patience = 0.2
        try await hang(page, for: 2500)
        lab.browser.run(.closeTab)
        try await lab.until("pregunta") { asks(lab) }
        try press(lab, 1)
        try await lab.until("se quita la pregunta") { lab.browser.window.attachedSheet == nil }
        #expect(try await page.evaluateJavaScript("a.value") as? String == "hola")
        try await Task.sleep(for: .milliseconds(500))
        #expect(lab.browser.pane(for: page) != nil)
        #expect(!asks(lab))
    }

    @Test("si la página contesta con la pregunta abierta, una sola respuesta sirve para las dos")
    func oneAnswerIsEnough() async throws {
        let (lab, page) = try await labWithSomethingWritten(guarded)
        try await hang(page, for: 2000)
        lab.browser.run(.closeTab)
        try await lab.until("pregunta") { asks(lab) }
        try await Task.sleep(for: .milliseconds(1800))
        try press(lab, 1)
        try await lab.until("se quita la pregunta") { lab.browser.window.attachedSheet == nil }
        try await Task.sleep(for: .milliseconds(500))
        #expect(!asks(lab))
        #expect(try await page.evaluateJavaScript("a.value") as? String == "hola")
        lab.browser.run(.closeTab)
        try await lab.until("al cerrar otra vez vuelve a preguntar") { asks(lab) }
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

    private func closing(_ lab: Lab) -> () -> Bool {
        var closed = false
        lab.browser.onClose = { closed = true }
        return { closed }
    }

    private func pressCloseButton(_ lab: Lab) {
        if lab.browser.windowShouldClose(lab.browser.window) { lab.browser.window.close() }
    }

    @Test("una ventana sin nada que perder se cierra al instante")
    func ordinaryWindowsCloseAtOnce() async throws {
        let (lab, _) = try await labWithTwoTabs("hola")
        #expect(lab.browser.windowShouldClose(lab.browser.window))
    }

    @Test("cerrar la ventana enseña la pestaña con algo sin guardar y pregunta: quedarse la conserva entera, salir la cierra")
    func closingTheWindowAsks() async throws {
        let (lab, page) = try await labWithSomethingWritten(guarded)
        let closed = closing(lab)
        lab.browser.run(.newTab)
        let tabs = lab.browser.tabs.tabs.count
        pressCloseButton(lab)
        try await lab.until("pregunta") { asks(lab) }
        #expect(texts(lab.browser.window.attachedSheet?.contentView).contains { $0.contains("sitio.example") })
        #expect(lab.browser.focusedPane?.webView === page)
        try press(lab, 1)
        try await lab.until("se quita la pregunta") { lab.browser.window.attachedSheet == nil }
        #expect(try await page.evaluateJavaScript("a.value") as? String == "hola")
        #expect(lab.browser.tabs.tabs.count == tabs)
        #expect(!closed())
        pressCloseButton(lab)
        try await lab.until("vuelve a preguntar") { asks(lab) }
        try press(lab, 0)
        try await lab.until("se cierra") { closed() }
    }

    @Test("varias páginas con cambios se cuentan en una sola pregunta")
    func severalPagesAskOnce() async throws {
        let (lab, _) = try await labWithSomethingWritten(guarded)
        let closed = closing(lab)
        lab.browser.run(.newTab)
        try await lab.show(guarded, at: "https://otro.example/")
        _ = try await lab.page.evaluateJavaScript(write)
        pressCloseButton(lab)
        try await lab.until("pregunta") { asks(lab) }
        #expect(texts(lab.browser.window.attachedSheet?.contentView).contains { $0.contains("sitio.example") && $0.contains("otro.example") })
        try press(lab, 0)
        try await lab.until("se cierra") { closed() }
    }

    @Test("si las páginas no ponen pegas, la ventana se cierra sin preguntar")
    func willingPagesLetTheWindowClose() async throws {
        let (lab, _) = try await labWithSomethingWritten(willing)
        lab.browser.patience = 60
        let closed = closing(lab)
        pressCloseButton(lab)
        try await lab.until("se cierra") { closed() || asks(lab) }
        #expect(closed())
    }

    @Test("una página colgada no retiene la ventana, salvo que tenga algo escrito", arguments: [true, false])
    func hungPagesHoldTheWindowOnlyWithEdits(edited: Bool) async throws {
        let (lab, page) = try await edited ? labWithSomethingWritten(guarded) : labWithTwoTabs(guarded)
        if !edited { _ = try await page.evaluateJavaScript(write) }
        let closed = closing(lab)
        try await hang(page, for: 3000)
        pressCloseButton(lab)
        try await lab.until("contesta") { closed() || asks(lab) }
        #expect(asks(lab) == edited)
        guard edited else { return }
        try press(lab, 1)
        #expect(try await page.evaluateJavaScript("a.value") as? String == "hola")
        try await Task.sleep(for: .milliseconds(300))
        #expect(!asks(lab))
        #expect(!closed())
    }

    @Test("salir de Nada pregunta ventana por ventana, y quedarse en una cancela la salida")
    func quittingAsksEveryWindow() async throws {
        let (first, _) = try await labWithSomethingWritten(guarded)
        let (second, _) = try await labWithSomethingWritten(guarded)
        var leaves: Bool?
        BrowserController.confirmLeavingPages(of: [first.browser, second.browser][...]) { leaves = $0 }
        try await first.until("pregunta la primera") { asks(first) }
        #expect(!asks(second))
        try press(first, 0)
        try await second.until("pregunta la segunda") { asks(second) }
        #expect(leaves == nil)
        try press(second, 1)
        try await second.until("se decide") { leaves != nil }
        #expect(leaves == false)
    }

    @Test("salir sin nada que perder no espera a nadie")
    func quittingWithNothingToLoseIsImmediate() async throws {
        let (lab, _) = try await labWithTwoTabs("hola")
        var leaves: Bool?
        BrowserController.confirmLeavingPages(of: [lab.browser][...]) { leaves = $0 }
        #expect(leaves == true)
    }
}
