import AppKit
import NadaCore
import Testing
@testable import Nada

@Suite("La ventana sigue siendo usable en los extremos", .serialized)
@MainActor
struct WindowTests {
    @Test("la paleta cabe entera en una ventana estrecha y no crece más de la cuenta en una ancha", arguments: [(420, 388), (1200, 560)] as [(CGFloat, CGFloat)])
    func paletteFits(window: CGFloat, palette: CGFloat) throws {
        let lab = Lab()
        lab.browser.window.setContentSize(NSSize(width: window, height: 500))
        lab.browser.run(.newTab)
        lab.browser.run(.openLocation)
        let root = try #require(lab.browser.window.contentView)
        root.layoutSubtreeIfNeeded()
        #expect(root.bounds.width == window)
        let view = try #require(root.subviews.first { $0 is PaletteView })
        #expect(view.frame.width == palette)
        #expect(abs(view.frame.midX - root.bounds.midX) <= 0.5)
    }

    @Test("la ventana no se puede encoger hasta que no se vea nada")
    func windowHasAMinimumSize() {
        let size = Lab().browser.window.contentMinSize
        #expect(size.width >= 400 && size.height >= 300)
    }

    @Test("una dirección que WebKit se niega a abrir dice por qué, en vez de dejar la página en blanco")
    func refusedAddressesAreExplained() async throws {
        let lab = Lab()
        lab.browser.run(.open(URL(string: "http://127.0.0.1:1/")!))
        try await lab.until("sale el error") { lab.browser.focusedPane?.failedURL?.port == 1 }
    }
}
