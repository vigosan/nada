import AppKit
import NadaCore
import Testing
import WebKit
@testable import Nada

@Suite("La ventana cumple lo que promete el núcleo cuando hay páginas de verdad", .serialized)
@MainActor
struct BrowserControllerTests {
    @Test("una página no abre pestañas por su cuenta, solo cuando la persona pulsa algo")
    func pagesCannotOpenTabsOnTheirOwn() async throws {
        let lab = Lab()
        try await lab.show("<script>window.abierta = window.open('about:blank') !== null</script>")
        #expect(try await lab.page.evaluateJavaScript("abierta") as? Bool == false)
        #expect(lab.browser.remoteTabs.count == 1)
    }

    @Test("un panel vacío no arrastra consigo la pestaña entera al guardar la sesión")
    func emptyPaneDoesNotLoseTheTab() async throws {
        let lab = Lab()
        try await lab.show("hola")
        lab.browser.run(.split(.horizontal))
        #expect(lab.browser.session?.tabs.map(\.url.absoluteString) == ["https://sitio.example/"])
    }

    @Test("una ventana privada no deja sesión ni historial")
    func privateWindowLeavesNothing() async throws {
        let lab = Lab(isPrivate: true)
        try await lab.show("hola")
        #expect(lab.browser.session == nil)
        #expect(lab.library.history.entries.isEmpty)
    }

    @Test("una pestaña cerrada se puede reabrir hasta que se borra el historial")
    func clearedHistoryForgetsClosedTabs() async throws {
        let lab = Lab()
        try await lab.show("hola")
        lab.browser.run(.newTab)
        lab.browser.run(.selectTab(0))
        lab.browser.run(.closeTab)
        #expect(lab.browser.session?.closed.count == 1)
        lab.browser.forgetClosedPages()
        #expect(lab.browser.session?.closed.isEmpty == true)
    }
}
