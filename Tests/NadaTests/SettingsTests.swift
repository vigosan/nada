import NadaCore
import Testing
import WebKit
@testable import Nada

private final class SlowModule: BrowserModule {
    var value = "esperando"
    let commands: [ModuleCommand] = []
    var settings: [Setting] { [Setting(id: "lenta", title: "Lenta", value: value)] }

    func configure(_ configuration: WKWebViewConfiguration) {}
    func run(_ commandID: String) {}
    func changeSetting(_ settingID: String) {}
}

@Suite("Los ajustes abiertos dicen lo que pasa ahora, no lo que pasaba al abrirlos")
@MainActor
struct SettingsTests {
    @Test("cuando un ajuste termina de cambiar por su cuenta, su valor cambia a la vista")
    func openSettingsFollowChanges() {
        let module = SlowModule()
        let lab = Lab(modules: [module])
        lab.browser.run(.openSettings)
        #expect(lab.browser.paletteValues.contains("esperando"))
        module.value = "ahora"
        lab.browser.settingsChanged()
        #expect(lab.browser.paletteValues.contains("ahora"))
        #expect(!lab.browser.paletteValues.contains("esperando"))
    }

    @Test("un cambio de ajustes no toca la lista si se está buscando otra cosa")
    func otherListsStayAsTheyAre() {
        let module = SlowModule()
        let lab = Lab(modules: [module])
        lab.browser.run(.togglePalette)
        let before = lab.browser.paletteItems
        module.value = "ahora"
        lab.browser.settingsChanged()
        #expect(lab.browser.paletteItems == before)
    }
}
