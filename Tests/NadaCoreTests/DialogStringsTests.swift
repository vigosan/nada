import Testing
@testable import NadaCore

@Suite("La pregunta de salir dice dónde se perderían cambios")
struct DialogStringsTests {
    @Test("cada sitio sale una vez, aunque tenga varias pestañas")
    func repeatedSitesAppearOnce() {
        #expect(Strings.changesWouldBeLost(in: ["a.es", "a.es", "b.es"])[.es] == "Se perderían los cambios sin guardar en a.es, b.es.")
    }

    @Test("con muchos sitios la frase sigue cabiendo y dice cuántos faltan")
    func longListsAreCut() {
        #expect(Strings.changesWouldBeLost(in: ["a", "b", "c", "d", "e"])[.en] == "Unsaved changes would be lost in a, b, c and 2 more.")
    }
}
