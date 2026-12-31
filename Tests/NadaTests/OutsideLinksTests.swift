import AppKit
import NadaCore
import Testing
import WebKit
@testable import Nada

@Suite("Un enlace que es de otra app se le pasa a esa app y la página se queda donde estaba", .serialized)
@MainActor
struct OutsideLinksTests {
    private final class Opened {
        var urls: [String] = []
    }

    private func lab(app: String?) -> (Lab, Opened) {
        let lab = Lab()
        let opened = Opened()
        lab.browser.otherApps = OtherApps(name: { _ in app }, open: { opened.urls.append($0.absoluteString) })
        return (lab, opened)
    }

    private func follow(_ address: String, in lab: Lab) async throws {
        _ = try await lab.page.evaluateJavaScript("location.href = '\(address)'; 0")
    }

    @Test("abrir otra app se pregunta, y al aceptar recibe el enlace sin tocar la página")
    func acceptedLinkGoesToItsApp() async throws {
        let (lab, opened) = lab(app: "Zoom")
        try await lab.show("reunión")
        try await follow("zoommtg://zoom.us/join?confno=1", in: lab)
        try await lab.until("se pregunta") { lab.browser.shownQuestion != nil }
        #expect(lab.browser.shownQuestion?.alert.messageText == Strings.openInApp("Zoom")[appLanguage])
        #expect(opened.urls.isEmpty)
        lab.browser.shownQuestion?.alert.buttons[0].performClick(nil)
        try await lab.until("se abre") { opened.urls == ["zoommtg://zoom.us/join?confno=1"] }
        #expect(lab.page.title == "Prueba")
        #expect(lab.browser.focusedPane?.failedURL == nil)
    }

    @Test("una página que insiste no vuelve a preguntar tras un no, para que no se acabe aceptando por cansancio")
    func refusalIsRemembered() async throws {
        let (lab, opened) = lab(app: "Zoom")
        try await lab.show("<script>setInterval(() => { location.href = 'zoommtg://a' }, 50)</script>")
        try await lab.until("se pregunta") { lab.browser.shownQuestion != nil }
        try await Task.sleep(for: .milliseconds(300))
        #expect(lab.browser.focusedPane?.questions.count == 1)
        lab.browser.shownQuestion?.alert.buttons[1].performClick(nil)
        try await lab.until("se cierra") { lab.browser.window.attachedSheet == nil }
        try await Task.sleep(for: .milliseconds(300))
        #expect(lab.browser.focusedPane?.questions.isEmpty == true)
        #expect(opened.urls.isEmpty)
        #expect(lab.page.title == "Prueba")
    }

    @Test("si no hay app para el enlace, la página no se rompe ni sale un aviso que nadie ha pedido")
    func unknownAppIsIgnored() async throws {
        let (lab, opened) = lab(app: nil)
        try await lab.show("<script>setTimeout(() => { location.href = 'desconocido://a' }, 50)</script>")
        try await Task.sleep(for: .milliseconds(300))
        #expect(lab.browser.focusedPane?.questions.isEmpty == true)
        #expect(opened.urls.isEmpty)
        #expect(lab.page.title == "Prueba")
    }
}
