import AppKit
import NadaCore
import Testing
@testable import Nada

@Suite("Los paneles se reparten la ventana sin quedarse en nada", .serialized)
@MainActor
struct PanesTests {
    private func paneCount(_ lab: Lab) -> Int {
        lab.browser.panesInOrder.count
    }

    @Test("dividir se para cuando no cabe otro panel, y lo dice")
    func splittingStopsWhenThereIsNoRoom() throws {
        let lab = Lab()
        lab.browser.window.setContentSize(NSSize(width: 700, height: 500))
        for _ in 0..<3 { lab.browser.run(.split(.horizontal)) }
        #expect(paneCount(lab) == 3)
        #expect(lab.browser.notice == Strings.noRoomForPane[appLanguage])
    }

    @Test("un enlace para otro panel se abre igual cuando no cabe a la derecha: abajo, y si tampoco, en una pestaña")
    func linksAreNeverLost() throws {
        let lab = Lab()
        lab.browser.window.setContentSize(NSSize(width: 300, height: 500))
        let link = URL(string: "about:blank")!
        lab.browser.openInPane(link, from: lab.page)
        #expect(paneCount(lab) == 2)
        #expect(lab.browser.notice == nil)
        lab.browser.openInPane(link, from: lab.page)
        #expect(paneCount(lab) == 3)
        #expect(lab.browser.notice == Strings.noRoomForPane[appLanguage])
    }

    @Test("el divisor se agarra con el ratón y los paneles lo siguen")
    func draggingTheDividerResizesPanes() throws {
        let lab = Lab()
        lab.browser.window.setContentSize(NSSize(width: 1000, height: 600))
        lab.browser.run(.split(.horizontal))
        lab.browser.run(.togglePalette)
        let panes = try #require(lab.browser.focusedPane?.view.superview)
        panes.layoutSubtreeIfNeeded()
        let middle = CGPoint(x: panes.bounds.width / 2 - 1, y: 200)
        let grabbed = try #require(panes.hitTest(panes.convert(middle, to: panes.superview)))
        #expect(lab.browser.panesInOrder.allSatisfy { !grabbed.isDescendant(of: $0.view) })
        let target = panes.convert(CGPoint(x: panes.bounds.width * 0.7, y: 200), to: nil)
        let drag = try #require(NSEvent.mouseEvent(
            with: .leftMouseDragged, location: target, modifierFlags: [], timestamp: 0,
            windowNumber: lab.browser.window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1
        ))
        grabbed.mouseDragged(with: drag)
        panes.layoutSubtreeIfNeeded()
        #expect(abs((lab.browser.focusedPane?.view.frame.minX ?? 0) - panes.bounds.width * 0.7) <= 1)
    }
}
