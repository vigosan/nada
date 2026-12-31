import AppKit
import NadaCore
import Testing
import WebKit
@testable import Nada

@Suite("Lo que pregunta una página se queda en su pestaña", .serialized)
@MainActor
struct QuestionsTests {
    private func texts(_ view: NSView?) -> [String] {
        guard let view else { return [] }
        return ((view as? NSTextField).map { [$0.stringValue] } ?? []) + view.subviews.flatMap(texts)
    }

    private func asks(_ lab: Lab, _ message: String) -> Bool {
        texts(lab.browser.window.attachedSheet?.contentView).contains(message)
    }

    private func press(_ lab: Lab, _ button: Int) throws {
        func buttons(_ view: NSView) -> [NSButton] { ((view as? NSButton).map { [$0] } ?? []) + view.subviews.flatMap(buttons) }
        let sheet = try #require(lab.browser.window.attachedSheet?.contentView)
        try #require(buttons(sheet).first { $0.tag == NSApplication.ModalResponse.alertFirstButtonReturn.rawValue + button }).performClick(nil)
    }

    private func later(_ script: String) -> String {
        "setTimeout(() => { \(script) }, 0); 0"
    }

    @Test("el aviso de una pestaña de fondo no tapa la que se está leyendo: espera a que se vuelva a ella")
    func backgroundAlertWaits() async throws {
        let lab = Lab()
        try await lab.show("uno")
        let asking = lab.page
        lab.browser.run(.newTab)
        _ = try await asking.evaluateJavaScript(later("alert('hola'); document.title = 'Seguida'"))
        try await lab.until("la pestaña espera") { lab.browser.pane(for: asking)?.questions.count == 1 }
        #expect(lab.browser.window.attachedSheet == nil)
        lab.browser.run(.selectTab(0))
        try await lab.until("el aviso sale al volver") { asks(lab, "hola") }
        try press(lab, 0)
        try await lab.until("la página sigue") { asking.title == "Seguida" }
    }

    @Test("cambiar de pestaña con el aviso a la vista lo aparta sin contestarlo, y al volver sigue ahí")
    func leavingTheTabKeepsTheQuestion() async throws {
        let lab = Lab()
        try await lab.show("uno")
        let asking = lab.page
        _ = try await asking.evaluateJavaScript(later("document.title = confirm('¿seguro?') ? 'Sí' : 'No'"))
        try await lab.until("sale la pregunta") { asks(lab, "¿seguro?") }
        lab.browser.run(.newTab)
        try await lab.until("la otra pestaña queda libre") { lab.browser.window.attachedSheet == nil }
        #expect(asking.title == "Prueba")
        lab.browser.run(.selectTab(0))
        try await lab.until("vuelve a salir") { asks(lab, "¿seguro?") }
        try press(lab, 0)
        try await lab.until("vale la respuesta de la persona") { asking.title == "Sí" }
    }

    @Test("cerrar la pestaña que pregunta se lleva su aviso, para no dejar la ventana bloqueada")
    func closingTheTabDismissesItsQuestion() async throws {
        let lab = Lab()
        try await lab.show("uno")
        lab.browser.run(.newTab)
        lab.browser.run(.selectTab(0))
        _ = try await lab.page.evaluateJavaScript(later("alert('hola'); alert('otra vez')"))
        try await lab.until("sale el aviso") { asks(lab, "hola") }
        lab.browser.run(.closeTab)
        try await lab.until("la ventana queda libre") { lab.browser.window.attachedSheet == nil }
        #expect(lab.browser.remoteTabs.count == 1)
    }

    @Test("una página que repite avisos se puede callar sin cerrarla")
    func repeatedDialogsCanBeSilenced() async throws {
        let lab = Lab()
        try await lab.show("uno")
        _ = try await lab.page.evaluateJavaScript(later("for (let i = 1; i < 30; i++) alert('aviso ' + i); document.title = 'Libre'"))
        try await lab.until("sale el primero") { asks(lab, "aviso 1") }
        #expect(lab.browser.shownQuestion?.alert.showsSuppressionButton == false)
        try press(lab, 0)
        try await lab.until("sale el segundo") { asks(lab, "aviso 2") }
        lab.browser.shownQuestion?.alert.suppressionButton?.state = .on
        try press(lab, 0)
        try await lab.until("la página termina sola") { lab.page.title == "Libre" }
    }
}
