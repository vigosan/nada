import Testing
@testable import NadaCore

@Suite("La barra de menús enseña todo lo que el navegador sabe hacer, cada cosa en su sitio")
struct MenuLayoutTests {
    private func commands(in entries: [MenuEntry]) -> [String] {
        entries.flatMap { entry -> [String] in
            switch entry {
            case .command(let name, _): [name]
            case .submenu(_, _, let children): commands(in: children)
            case .system, .separator: []
            }
        }
    }

    @Test("cada orden aparece una sola vez en los menús, así ninguna queda escondida ni duplicada")
    func everyCommandIsPlacedOnce() {
        let placed = MenuLayout.menus.flatMap { commands(in: $0.entries) }
        #expect(placed.sorted() == Command.all.map(\.name).sorted())
    }

    @Test("los menús siguen el orden habitual de una app de Mac, con Ventana y Ayuda al final")
    func menusFollowTheMacOrder() {
        #expect(MenuLayout.menus.map { $0.title[.es] } == ["Nada", "Archivo", "Edición", "Ver", "Historial", "Ventana", "Ayuda"])
    }

    @Test("moverse entre paneles y cambiar su tamaño van en submenús para no alargar el menú Ventana")
    func paneCommandsAreGrouped() throws {
        let window = try #require(MenuLayout.menus.first { $0.title == Strings.windowMenu })
        let submenus = window.entries.compactMap { entry -> String? in
            if case .submenu(let title, _, _) = entry { return title[.es] }
            return nil
        }
        #expect(submenus == ["Ir a la pestaña", "Ir al panel", "Mover divisor"])
    }

    @Test("abrir el archivo de configuración va en el menú Nada junto a recargarla, porque se usan una detrás de otra")
    func configFileSitsNextToReload() throws {
        let nada = try #require(MenuLayout.menus.first { $0.title == Text("Nada") })
        let names = commands(in: nada.entries)
        let reload = try #require(names.firstIndex(of: "reload_config"))
        #expect(names.firstIndex(of: "open_config") == reload - 1)
    }

    @Test("Ventana y Ayuda se reconocen en cualquier idioma, porque macOS solo les añade sus entradas si Nada se los señala")
    func windowAndHelpMenusAreRecognisedInEveryLanguage() {
        #expect(MenuLayout.menus.filter { $0.title == Strings.windowMenu }.count == 1)
        #expect(MenuLayout.menus.filter { $0.title == Strings.helpMenu }.count == 1)
        #expect(Strings.windowMenu[.en] == "Window")
        #expect(Strings.helpMenu[.en] == "Help")
    }

    @Test("los menús en inglés usan los nombres de siempre de una app de Mac")
    func menusUseTheStandardEnglishNames() {
        #expect(MenuLayout.menus.map { $0.title[.en] } == ["Nada", "File", "Edit", "View", "History", "Window", "Help"])
        #expect(Strings.systemItems["quit"] == Text(en: "Quit Nada", es: "Salir de Nada"))
    }

    @Test("cada entrada del sistema que aparece en un menú tiene nombre: sin él saldría una fila en blanco")
    func everySystemEntryIsNamed() {
        func systems(in entries: [MenuEntry]) -> [String] {
            entries.flatMap { entry -> [String] in
                switch entry {
                case .system(let id): [id]
                case .submenu(_, _, let children): systems(in: children)
                default: []
                }
            }
        }
        for id in MenuLayout.menus.flatMap({ systems(in: $0.entries) }) {
            #expect(Strings.systemItems[id] != nil, "\(id)")
        }
    }

    @Test("la ayuda abre la página de soporte en el idioma de la persona, no siempre la española")
    func supportPageFollowsTheLanguage() {
        #expect(Strings.supportAddress[.en] == "https://nada.vicent.io/support")
        #expect(Strings.supportAddress[.es] == "https://nada.vicent.io/es/soporte")
    }

    @Test("la guía se puede repetir desde la paleta y desde el menú Ayuda, que es donde alguien la buscaría")
    func theGuideCanBeOpenedAgain() throws {
        #expect(Palette.items(query: "guía", tabTitles: [], language: .es).first?.action == .openGuide)
        #expect(Palette.items(query: "getting started", tabTitles: [], language: .en).first?.action == .openGuide)
        let help = try #require(MenuLayout.menus.first { $0.title == Strings.helpMenu })
        #expect(commands(in: help.entries).contains("guide"))
    }
}
