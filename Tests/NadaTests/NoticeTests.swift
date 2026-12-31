import AppKit
import NadaCore
import Testing
import WebKit
@testable import Nada

@Suite("Una orden que no puede hacer nada lo dice, en vez de parecer rota", .serialized)
@MainActor
struct NoticeTests {
    @Test("buscar algo que no está se avisa, y encontrarlo no molesta")
    func missingTextIsAnnounced() async throws {
        let lab = Lab()
        try await lab.show("una página corta")
        lab.browser.run(.find("corta", backwards: false))
        try await Task.sleep(for: .milliseconds(300))
        #expect(lab.browser.notice == nil)
        lab.browser.run(.find("larga", backwards: false))
        try await lab.until("sale el aviso") { lab.browser.notice == Strings.notFound("larga")[appLanguage] }
    }

    @Test("las órdenes de vídeo avisan cuando no hay vídeo", arguments: [
        PaletteAction.fillVideo, .pictureInPicture, .playbackSpeed(faster: true),
    ])
    func missingVideoIsAnnounced(action: PaletteAction) async throws {
        let lab = Lab()
        try await lab.show("sin vídeo")
        lab.browser.run(action)
        try await lab.until("sale el aviso") { lab.browser.notice == Strings.noVideo[appLanguage] }
    }

    @Test("reabrir sin pestañas cerradas lo dice")
    func nothingToReopenIsAnnounced() {
        let lab = Lab()
        lab.browser.run(.reopenTab)
        #expect(lab.browser.notice == Strings.noClosedTabs[appLanguage])
    }

    @Test("el aviso se va solo")
    func noticeGoesAway() async throws {
        let lab = Lab()
        lab.browser.show(notice: "hola", for: 0.1)
        #expect(lab.browser.notice == "hola")
        try await lab.until("se va") { lab.browser.notice == nil }
    }

    @Test("al recargar una configuración con errores se enseñan, y sin errores se confirma")
    func reloadingShowsProblems() {
        let lab = Lab()
        lab.browser.show(notice: "hay errores", for: 6)
        lab.browser.configReloaded(Config(text: "tema = oscuro").errors)
        #expect(lab.browser.notice == nil)
        #expect(lab.browser.paletteItems == ["línea 1: opción desconocida «tema»", "line 1: unknown option \"tema\""].filter { $0.hasPrefix(appLanguage == .es ? "lí" : "li") })
        lab.browser.configReloaded([])
        #expect(lab.browser.notice == Strings.configReloaded[appLanguage])
    }
}
