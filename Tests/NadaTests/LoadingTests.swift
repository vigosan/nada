import AppKit
import NadaCore
import Testing
import WebKit
@testable import Nada

private final class SlowModule: BrowserModule {
    var commands: [ModuleCommand] = []
    var settings: [Setting] = []
    private var waiting: [() -> Void] = []

    func configure(_ configuration: WKWebViewConfiguration) {}
    func run(_ commandID: String) {}
    func changeSetting(_ settingID: String) {}
    func whenReady(_ action: @escaping () -> Void) { waiting.append(action) }

    func finish() {
        waiting.forEach { $0() }
        waiting = []
    }
}

@Suite("Mientras se preparan los filtros no se pierde ninguna página", .serialized)
@MainActor
struct LoadingTests {
    private let first = URL(string: "https://uno.invalid/")!
    private let second = URL(string: "https://dos.invalid/")!

    @Test("abrir dos enlaces seguidos abre dos pestañas, aunque la primera aún no haya empezado a cargar")
    func secondLinkDoesNotReplaceTheFirst() {
        let lab = Lab(modules: [SlowModule()])
        lab.browser.open(first)
        lab.browser.open(second)
        #expect(lab.browser.panesInOrder.map(\.address) == [first, second])
        #expect(lab.browser.session?.tabs.map(\.url) == [first, second])
    }

    @Test("escribir otra dirección durante la espera gana a la anterior")
    func lastTypedAddressWins() async throws {
        let module = SlowModule()
        let lab = Lab(modules: [module])
        lab.browser.open(first)
        lab.browser.run(.open(second))
        module.finish()
        #expect(lab.browser.focusedPane?.address == second)
        #expect(lab.page.url == second)
    }
}
