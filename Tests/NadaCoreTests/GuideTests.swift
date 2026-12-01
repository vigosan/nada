import Foundation
import Testing
@testable import NadaCore

@Suite("La guía de inicio avanza con lo que la persona hace de verdad")
struct GuideTests {
    private let all = GuideStep.allCases

    @Test("recorre los seis pasos cuando se hacen en orden")
    func walksThroughEveryStepInOrder() {
        var guide = Guide(steps: all)
        #expect(guide.step == .palette)
        guide.observe(GuideFacts(paletteOpen: true))
        #expect(guide.step == .split)
        guide.observe(GuideFacts(paletteOpen: true, paneCount: 2, guideFocused: false))
        #expect(guide.step == .open)
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, guideFocused: false))
        #expect(guide.step == .hint)
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, hintsShown: true, guideFocused: false))
        #expect(guide.step == .hint && guide.hintsShown)
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, hintUsed: true, guideFocused: false))
        #expect(guide.step == .back)
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, guideFocused: true))
        #expect(guide.step == .close)
    }

    @Test("empezar con el foco en la guía no cuenta como haber vuelto a ella")
    func startingOnTheGuideIsNotComingBack() {
        var guide = Guide(steps: all)
        guide.observe(GuideFacts(guideFocused: true))
        #expect(guide.step == .palette)
    }

    @Test("abrir una dirección desde la guía la deja al lado y salta a pulsar un enlace")
    func openingFromTheGuideSkipsAhead() {
        var guide = Guide(steps: all)
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, guideFocused: false))
        #expect(guide.step == .hint)
    }

    @Test("si se cierra el panel de práctica vuelve a pedir partir la ventana, no algo imposible")
    func closingThePracticePaneGoesBackToSplitting() {
        var guide = Guide(steps: all)
        guide.observe(GuideFacts(paletteOpen: true, paneCount: 2, practiceHasPage: true, guideFocused: false))
        guide.observe(GuideFacts(paneCount: 1))
        #expect(guide.step == .split)
    }

    @Test("lo ya aprendido no se repite: tras pulsar un enlace y reabrir el panel, toca volver a la guía")
    func whatWasLearnedIsNotAskedAgain() {
        var guide = Guide(steps: all)
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, hintUsed: true, guideFocused: false))
        guide.observe(GuideFacts(paneCount: 1))
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, guideFocused: false))
        #expect(guide.step == .back)
    }

    @Test("sin el paso de los enlaces, de abrir una dirección se pasa a volver")
    func aMissingStepIsJumped() {
        var guide = Guide(steps: [.palette, .split, .open, .back, .close])
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, guideFocused: false))
        #expect(guide.step == .back)
    }

    @Test("con los atajos de fábrica enseña las seis teclas")
    func factoryShortcutsTeachSixKeys() {
        let keys = Guide.keys(bindings: KeyBindings(config: ""), vimKeys: true, split: .horizontal)
        #expect(keys.map(\.step) == GuideStep.allCases)
        #expect(keys.map(\.keys) == ["⌘K", "⌘D", "↵", "f", "⌥⌘←", "⌘W"])
    }

    @Test("la tecla para volver apunta hacia donde quedó la guía")
    func theWayBackPointsAtTheGuide() {
        let keys = Guide.keys(bindings: KeyBindings(config: ""), vimKeys: true, split: .vertical)
        #expect(keys.first { $0.step == .back }?.keys == "⌥⌘↑")
    }

    @Test("un paso sin tecla no se enseña, y la guía sigue teniendo final")
    func stepsWithoutAKeyAreLeftOut() {
        let rebound = KeyBindings(config: "keybind = ctrl+p=palette\nkeybind = opt+cmd+left=unbind")
        let keys = Guide.keys(bindings: rebound, vimKeys: false, split: .horizontal)
        #expect(keys.map(\.step) == [.palette, .split, .open, .close])
        #expect(keys.first?.keys == "⌃P")
        let noSplit = Guide.keys(bindings: KeyBindings(config: "keybind = cmd+d=unbind"), vimKeys: true, split: .horizontal)
        #expect(noSplit.map(\.step) == [.palette, .close])
    }

    @Test("solo la ve quien llega de nuevo: ni quien actualiza, ni una ventana privada, ni dos veces")
    func onlyANewPersonSeesTheGuide() {
        #expect(Guide.showsOnLaunch(shown: false, hasSession: false, hasHistory: false, isPrivate: false))
        #expect(!Guide.showsOnLaunch(shown: true, hasSession: false, hasHistory: false, isPrivate: false))
        #expect(!Guide.showsOnLaunch(shown: false, hasSession: true, hasHistory: false, isPrivate: false))
        #expect(!Guide.showsOnLaunch(shown: false, hasSession: false, hasHistory: true, isPrivate: false))
        #expect(!Guide.showsOnLaunch(shown: false, hasSession: false, hasHistory: false, isPrivate: true))
    }
}
