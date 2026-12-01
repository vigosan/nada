import Foundation
import Testing
@testable import NadaCore

@Suite("Nada habla el idioma que macOS elegiría para una app en inglés y español")
struct LanguageTests {
    @Test(
        "gana el primer idioma de la lista de la persona que Nada tenga, como hace macOS con sus propios diálogos",
        arguments: [
            (["es-ES"], Language.es), (["es-419"], .es), (["ca-ES", "es-ES", "en-US"], .es),
            (["en-GB", "es-ES"], .en), (["fr-FR"], .en), ([], .en), (["ES"], .es),
        ]
    )
    func languageFollowsTheFirstSupportedPreference(preferred: [String], expected: Language) {
        #expect(Language.matching(preferred) == expected)
    }

    @Test("un texto da su versión en cada idioma, y un nombre propio es el mismo en los dos")
    func textAnswersInEachLanguage() {
        let text = Text(en: "New tab", es: "Pestaña nueva")
        #expect(text[.en] == "New tab")
        #expect(text[.es] == "Pestaña nueva")
        #expect(Text("Nada")[.en] == Text("Nada")[.es])
    }
}
