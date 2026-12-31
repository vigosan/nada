import Foundation
import NadaCore
import Testing
@testable import Nada

@Suite("La guía acompaña los primeros pasos y se aparta sin dejar rastro", .serialized)
@MainActor
struct GuideTourTests {
    @Test("pedirla dos veces lleva a la misma pestaña, y saltarla la cierra")
    func openingTwiceReusesTheTab() async throws {
        let lab = Lab()
        lab.browser.run(.openGuide)
        let guide = try #require(lab.browser.focusedPane)
        #expect(guide.isGuide)
        lab.browser.run(.newTab)
        lab.browser.run(.openGuide)
        #expect(lab.browser.focusedPane === guide)
        #expect(lab.browser.panesInOrder.filter(\.isGuide).count == 1)
        lab.browser.endGuide()
        #expect(lab.browser.panesInOrder.contains { $0.isGuide } == false)
    }

    @Test("mientras dura se puede saltar desde la paleta; después esa orden desaparece")
    func skippingIsOfferedOnlyDuringTheGuide() {
        let lab = Lab()
        let skip = Strings.skipGuide[appLanguage]
        let offered: () -> Bool = {
            if !lab.browser.paletteItems.isEmpty { lab.browser.run(.togglePalette) }
            lab.browser.run(.togglePalette)
            return lab.browser.paletteItems.contains { $0.contains(skip) }
        }
        lab.browser.run(.openGuide)
        #expect(offered())
        lab.browser.endGuide()
        #expect(!offered())
    }

    @Test("la guía no se guarda en la sesión ni entre las pestañas cerradas")
    func guideIsNotRemembered() {
        let lab = Lab()
        lab.browser.open(URL(string: "https://uno.invalid/")!)
        lab.browser.run(.openGuide)
        #expect(lab.browser.session?.tabs.map(\.url.absoluteString) == ["https://uno.invalid/"])
        lab.browser.endGuide()
        #expect(lab.browser.session?.closed == [])
    }
}
