import Foundation
import Testing
@testable import NadaCore

@Suite("La página de la guía enseña una tecla cada vez, en el idioma de la persona")
struct GuidePageTests {
    private let keys = Guide.keys(bindings: KeyBindings(config: ""), vimKeys: true, split: .horizontal)

    private func page(_ language: Language) -> String {
        GuidePage.html(keys: keys, language: language, background: "#1b1c27", foreground: "#cdd0e6", accent: "#6cc4f2", importFrom: nil)
    }

    @Test("dibuja cada tecla por separado para que se lea como teclado, no como texto")
    func drawsEachKeyOnItsOwn() {
        #expect(page(.es).contains("<kbd>⌘</kbd><kbd>K</kbd>"))
        #expect(page(.es).contains("data-step=\"split\""))
    }

    @Test("habla español o inglés y lo declara, para que el lector de pantalla lo lea bien")
    func speaksTheLanguageOfThePerson() {
        #expect(page(.es).contains("lang=\"es\"") && page(.es).contains("Parte la ventana en dos"))
        #expect(page(.en).contains("lang=\"en\"") && page(.en).contains("Split the window in two"))
        #expect(page(.en).contains("<title>Getting started</title>"))
    }

    @Test("usa los colores del tema activo, no unos fijos")
    func usesTheThemeColours() {
        let html = GuidePage.html(keys: keys, language: .es, background: "#ffffff", foreground: "#111111", accent: "#ff0000", importFrom: nil)
        #expect(html.contains("#ffffff") && html.contains("#111111") && html.contains("#ff0000"))
        #expect(!html.contains("#1b1c27"))
    }

    @Test("no enseña un paso que se ha omitido")
    func leavesOutMissingSteps() {
        let short = Guide.keys(bindings: KeyBindings(config: ""), vimKeys: false, split: .horizontal)
        let html = GuidePage.html(keys: short, language: .es, background: "#000000", foreground: "#ffffff", accent: "#ff0000", importFrom: nil)
        #expect(!html.contains("data-step=\"hint\""))
    }

    @Test("respeta «reducir movimiento» y avisa a Nada cuando se pulsa esc")
    func respectsReducedMotionAndReportsEscape() {
        #expect(page(.es).contains("prefers-reduced-motion: reduce"))
        #expect(page(.es).contains("messageHandlers.nadaGuide"))
    }

    @Test("la orden para cambiar de paso nombra el paso y lo que la página no puede saber sola")
    func theShowCommandNamesTheStep() {
        #expect(GuidePage.show(.hint, hintsShown: true, guideFocused: false) == "window.nadaGuide.show(\"hint\", true, false)")
    }

    @Test("el primer paso se ve nada más cargar, sin depender de que una animación llegue a correr con la ventana detrás")
    func firstStepNeedsNoAnimation() {
        #expect(!page(.es).contains("section { animation"))
        #expect(page(.es).contains("show(current, false)"))
    }
}
