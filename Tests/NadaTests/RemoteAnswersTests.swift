import NadaCore
import Testing
@testable import Nada

@MainActor
@Suite("Desde la terminal se lee cualquier pestaña sin cambiar la que estás mirando", .serialized)
struct RemoteAnswersTests {
    @Test("sin número se lee la pestaña activa y con número la que ocupa ese sitio en la lista")
    func readsTheChosenTab() async throws {
        let lab = Lab()
        try await lab.show("<p>primera</p>")
        lab.browser.run(.newTab)
        try await lab.show("<p>segunda</p>")
        #expect(await lab.browser.answer(.markdown(tab: nil)).output.hasSuffix("segunda"))
        let first = await lab.browser.answer(.markdown(tab: 1))
        #expect(first.ok)
        #expect(first.output.hasSuffix("primera"))
        #expect(lab.browser.remoteTabs.last?.active == true)
    }

    @Test("un número que no existe se dice, en vez de leer otra pestaña")
    func refusesAMissingTab() async throws {
        let lab = Lab()
        try await lab.show("<p>primera</p>")
        #expect(await lab.browser.answer(.markdown(tab: 0)) == RemoteResponse(ok: false, output: Strings.noTab(0)[appLanguage]))
        #expect(await lab.browser.answer(.markdown(tab: 9)) == RemoteResponse(ok: false, output: Strings.noTab(9)[appLanguage]))
    }

    @Test("una pestaña descargada enseña su dirección, y al leerla avisa de que está descargada en vez de salir vacía")
    func explainsAnUnloadedTab() async throws {
        let lab = Lab()
        try await lab.show("<p>primera</p>")
        let pane = try #require(lab.browser.focusedPane)
        pane.pending = pane.sessionPage
        #expect(lab.browser.remoteTabs.first?.url == "https://sitio.example/")
        #expect(await lab.browser.answer(.markdown(tab: 1)) == RemoteResponse(ok: false, output: Strings.tabNotLoaded[appLanguage]))
    }
}
