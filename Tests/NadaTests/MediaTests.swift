import Foundation
import NadaCore
import Testing
@testable import Nada

@Suite("Nada solo pregunta a menudo por el sonido donde puede haberlo", .serialized)
@MainActor
struct MediaTests {
    @Test("la pestaña que se ve y las que tienen vídeo se consultan siempre; las demás, de vez en cuando")
    func quietTabsAreLeftAlone() {
        let lab = Lab()
        lab.browser.run(.newTab)
        lab.browser.run(.newTab)
        let panes = lab.browser.panesInOrder
        panes[0].hasMedia = true
        #expect(lab.browser.panesToCheck(turn: 1).map(ObjectIdentifier.init) == [panes[0], panes[2]].map(ObjectIdentifier.init))
        #expect(lab.browser.panesToCheck(turn: BrowserController.turnsBetweenFullChecks).count == 3)
    }
}
