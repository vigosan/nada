import AppKit
import NadaCore
import Testing
import WebKit
@testable import Nada

private final class SiteModule: BrowserModule {
    let commands: [ModuleCommand] = []
    let settings: [Setting] = []
    var ran: [String] = []

    func configure(_ configuration: WKWebViewConfiguration) {}
    func run(_ commandID: String) {}
    func changeSetting(_ settingID: String) {}
    func commands(on site: String) -> [ModuleCommand] { [ModuleCommand(id: "aqui", title: "Aquí: \(site)")] }
    func run(_ commandID: String, on site: String, pages: [WKWebView]) { ran.append("\(commandID) \(site) \(pages.count)") }
}

@Suite("Las órdenes de un sitio actúan sobre el sitio que se está viendo", .serialized)
@MainActor
struct SiteCommandsTests {
    @Test("solo aparecen en una web, y alcanzan a sus otras pestañas pero no a las de otros sitios")
    func commandsFollowTheSite() async throws {
        let module = SiteModule()
        let lab = Lab(modules: [module])
        lab.browser.run(.togglePalette)
        lab.browser.run(.togglePalette)
        #expect(!lab.browser.paletteItems.contains { $0.hasPrefix("Aquí") })
        try await lab.show("uno", at: "https://otro.example/")
        for path in ["a", "b"] {
            lab.browser.run(.newTab)
            try await lab.show("uno", at: "https://www.sitio.example/\(path)")
        }
        lab.browser.run(.togglePalette)
        lab.browser.run(.togglePalette)
        #expect(lab.browser.paletteItems.contains("Aquí: sitio.example"))
        lab.browser.run(.module("aqui"))
        #expect(module.ran == ["aqui sitio.example 2"])
    }

    @Test("en una ventana privada no se ofrecen, porque dejarían escrito qué sitio se visitó")
    func privateWindowsDoNotOfferThem() async throws {
        let lab = Lab(modules: [SiteModule()], isPrivate: true)
        try await lab.show("uno")
        lab.browser.run(.togglePalette)
        lab.browser.run(.togglePalette)
        #expect(!lab.browser.paletteItems.contains { $0.hasPrefix("Aquí") })
    }
}
