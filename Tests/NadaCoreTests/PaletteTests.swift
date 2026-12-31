import Foundation
import Testing
@testable import NadaCore

@Suite("La paleta pone primero lo que la persona quiere hacer al pulsar intro")
struct PaletteTests {
    @Test("vacía enseña primero las pestañas abiertas, que es a lo que más se va, y después las órdenes")
    func emptyQueryStartsWithOpenTabs() {
        let items = Palette.items(query: "", tabTitles: ["Docs", "Correo"], language: .es)
        #expect(items.prefix(2).map(\.action) == [.selectTab(0), .selectTab(1)])
        #expect(items.map(\.action).contains(.newTab))
        #expect(items.map(\.action).contains(.toggleDevTools))
    }

    @Test("buscar «historia» no deja el borrado del historial bajo el intro: lo que destruye solo va primero si se escribe su nombre")
    func destructiveCommandsNeverBeatASearch() {
        let search = PaletteAction.open(AddressResolver.url(for: "historia")!)
        let items = Palette.items(query: "historia", tabTitles: [], language: .es).map(\.action)
        #expect(items.first != .clearHistory)
        #expect(items.firstIndex(of: search)! < items.firstIndex(of: .clearHistory)!)
        #expect(Palette.items(query: "cookies", tabTitles: [], language: .en).last?.action == .clearSiteData)
        #expect(Palette.items(query: "Borrar hist", tabTitles: [], language: .es).first?.action == .clearHistory)
    }

    @Test("el archivo de configuración se abre desde la paleta, sin tener que recordar en qué carpeta vive")
    func configFileOpensFromThePalette() {
        let items = Palette.items(query: "archivo de configuración", tabTitles: [], language: .es)
        #expect(items.first?.action == .editKeyBindings)
        #expect(KeyBindings(config: "keybind = cmd+shift+o=open_config").action(for: KeyCombo("cmd+shift+o")!) == .editKeyBindings)
    }

    @Test("la pestaña en la que ya estás no se ofrece: ir a ella no hace nada")
    func currentTabIsNotOffered() {
        let items = Palette.items(query: "", tabTitles: ["Docs", "Correo"], activeTab: 0, language: .es)
        #expect(items.first?.action == .selectTab(1))
        #expect(!items.map(\.action).contains(.selectTab(0)))
    }

    @Test("lo que solo tiene sentido como atajo no ocupa sitio en la paleta")
    func shortcutOnlyCommandsStayOutOfThePalette() {
        let actions = Palette.items(query: "", tabTitles: [], language: .es).map(\.action)
        for direction in [Direction.left, .right, .up, .down] {
            #expect(!actions.contains(.focusPane(direction)))
            #expect(!actions.contains(.resizePane(direction)))
        }
        #expect(!actions.contains(.togglePalette))
    }

    @Test("la dirección de la página se copia y se edita desde la paleta, porque la barra de pestañas solo la enseña")
    func addressActionsAreInThePalette() {
        let items = Palette.items(query: "", tabTitles: [], language: .es)
        let copy = items.first { $0.action == .copyAddress }
        #expect(copy?.title == "Copiar dirección")
        #expect(copy?.shortcut == "⇧⌘C")
        #expect(items.contains { $0.action == .openLocation && $0.shortcut == "⌘L" })
        #expect(Palette.items(query: "copiar dir", tabTitles: [], language: .es).first?.action == .copyAddress)
    }

    @Test("el vídeo se lleva a toda la ventana desde la paleta y con su atajo, porque YouTube solo ofrece modo cine o pantalla completa")
    func videoFillIsInThePalette() {
        let fill = Palette.items(query: "", tabTitles: [], language: .es).first { $0.action == .fillVideo }
        #expect(fill?.title == "Vídeo a toda la ventana")
        #expect(fill?.shortcut == "⇧⌘F")
        #expect(Palette.items(query: "video a toda", tabTitles: [], language: .es).first?.action == .fillVideo)
    }

    @Test("el vídeo sale a flotar desde la paleta y con su atajo, para seguir viéndolo mientras se trabaja en otra app")
    func pictureInPictureIsInThePalette() {
        let float = Palette.items(query: "", tabTitles: [], language: .es).first { $0.action == .pictureInPicture }
        #expect(float?.title == "Vídeo flotante")
        #expect(float?.shortcut == "⌥⌘P")
        #expect(Palette.items(query: "video flot", tabTitles: [], language: .es).first?.action == .pictureInPicture)
    }

    @Test("la velocidad del vídeo se cambia desde la paleta y con atajos que no chocan con los de YouTube")
    func playbackSpeedIsInThePalette() {
        let items = Palette.items(query: "", tabTitles: [], language: .es)
        #expect(items.first { $0.action == .playbackSpeed(faster: true) }?.title == "Acelerar vídeo")
        #expect(items.first { $0.action == .playbackSpeed(faster: true) }?.shortcut == "⌥⌘.")
        #expect(items.first { $0.action == .playbackSpeed(faster: false) }?.title == "Frenar vídeo")
        #expect(items.first { $0.action == .playbackSpeed(faster: false) }?.shortcut == "⌥⌘,")
    }

    @Test("una dirección se abre con intro aunque también coincida con una orden")
    func addressComesFirst() {
        let items = Palette.items(query: "example.com", tabTitles: ["example.com"], language: .es)
        #expect(items.first?.action == .open(URL(string: "https://example.com")!))
        #expect(items.contains { $0.action == .selectTab(0) })
    }

    private func visited(_ addresses: String...) -> History {
        var history = History()
        addresses.forEach { history.record(url: URL(string: $0)!, title: $0, at: Date(), newVisit: true) }
        return history
    }

    @Test("un dominio escrito entero abre ese dominio, no la última página que se leyó dentro de él")
    func wholeDomainBeatsAPageInsideIt() {
        let issue = "https://github.com/vigosan/nada/issues/1"
        let items = Palette.items(query: "github.com", tabTitles: [], history: visited(issue), language: .es).map(\.action)
        #expect(items.first == .open(URL(string: "https://github.com")!))
        #expect(items.contains(.open(URL(string: issue)!)))
        let suffixed = Palette.items(query: "example.com", tabTitles: [], history: visited("https://example.com.au/"), language: .es)
        #expect(suffixed.first?.action == .open(URL(string: "https://example.com")!))
    }

    @Test("un dominio a medio escribir sigue completándose con el sitio visitado")
    func partialDomainIsCompleted() {
        let site = "https://news.ycombinator.com/"
        let items = Palette.items(query: "news.ycomb", tabTitles: [], history: visited(site), language: .es)
        #expect(items.first?.action == .open(URL(string: site)!))
    }

    @Test("la portada ya visitada va primero con su título, porque es el mismo sitio que se ha escrito")
    func visitedFrontPageStaysFirst() {
        let items = Palette.items(query: "github.com", tabTitles: [], history: visited("https://www.github.com/"), language: .es)
        #expect(items.first?.action == .open(URL(string: "https://www.github.com/")!))
    }

    @Test("lo que parece un dominio también se puede buscar, justo debajo, porque muchos nombres llevan punto")
    func addressesCanAlsoBeSearched() {
        let items = Palette.items(query: "asp.net", tabTitles: ["asp.net"], language: .es).map(\.action)
        #expect(items.prefix(2) == [
            .open(URL(string: "https://asp.net")!),
            .open(URL(string: "https://duckduckgo.com/?q=asp.net")!),
        ])
    }

    @Test("una dirección con esquema no se ofrece como búsqueda: nadie busca eso")
    func fullAddressesAreNotSearched() {
        let items = Palette.items(query: "https://example.com", tabTitles: [], language: .es)
        #expect(items.map(\.action) == [.open(URL(string: "https://example.com")!)])
    }

    @Test("con muchas pestañas parecidas la búsqueda sigue a la vista, y las demás pestañas quedan debajo")
    func searchStaysVisible() {
        let search = PaletteAction.open(AddressResolver.url(for: "informe")!)
        let items = Palette.items(query: "informe", tabTitles: Array(repeating: "Informe", count: 50), language: .es).map(\.action)
        #expect(items.firstIndex(of: search) == Palette.visibleRows - 1)
        #expect(items.count == 51)
    }

    @Test("una orden se encuentra también por su nombre en inglés o el del archivo de configuración", arguments: [
        ("new tab", Language.es, PaletteAction.newTab), ("new_tab", .es, .newTab), ("recargar", .en, .reload), ("dev_too", .es, .toggleDevTools),
    ])
    func commandsAreFoundByTheirOtherNames(query: String, language: Language, action: PaletteAction) {
        #expect(Palette.items(query: query, tabTitles: [], language: language).first?.action == action)
    }

    @Test("las palabras valen en cualquier orden, pero sin quitarle el intro a la búsqueda")
    func looseWordsComeAfterTheSearch() {
        let items = Palette.items(query: "izquierda pestaña", tabTitles: [], language: .es).map(\.action)
        #expect(items == [.open(AddressResolver.url(for: "izquierda pestaña")!), .moveTab(forward: false)])
        let shortcuts = Palette.settingsItems(query: "izquierda pestaña", settings: [], language: .es)
        #expect(shortcuts.map(\.title) == ["Mover pestaña a la izquierda"])
    }

    @Test("una letra o dos no sacan órdenes por su nombre en otro idioma: serían resultados sin explicación")
    func shortTextsDoNotMatchOtherNames() {
        #expect(!Palette.items(query: "ne", tabTitles: [], language: .es).map(\.action).contains(.newTab))
    }

    @Test("un texto que coincide con una orden la ejecuta antes que buscarlo en la web")
    func commandBeatsSearch() {
        let items = Palette.items(query: "recar", tabTitles: [], language: .es)
        #expect(items.first?.action == .reload)
        #expect(items.last?.action == .open(AddressResolver.url(for: "recar")!))
    }

    @Test("se encuentra una orden sin escribir tildes ni mayúsculas")
    func matchingIgnoresCaseAndAccents() {
        #expect(Palette.items(query: "PESTANA nueva", tabTitles: [], language: .es).first?.action == .newTab)
    }

    @Test("un texto que no coincide con nada sigue sirviendo para buscar")
    func unmatchedTextStillSearches() {
        let items = Palette.items(query: "receta paella", tabTitles: [], language: .es)
        #expect(items.map(\.action) == [.open(AddressResolver.url(for: "receta paella")!)])
    }

    @Test("los errores de configuración se leen en la paleta y el intro abre el archivo para arreglarlos")
    func configErrorsOpenTheFile() {
        let errors = Config(text: "tema = oscuro\nfullscreen = si").errors
        let items = Palette.configErrorItems(query: "", errors: errors, language: .es)
        #expect(items.map(\.title) == ["línea 1: opción desconocida «tema»", "línea 2: «si» no vale para fullscreen"])
        #expect(items.allSatisfy { $0.action == .editKeyBindings })
        #expect(Palette.configErrorItems(query: "tema", errors: errors, language: .es).count == 1)
    }

    @Test("un módulo añade sus órdenes a la paleta sin que la paleta lo conozca")
    func moduleCommandsAreListedAndSearchable() {
        let command = ModuleCommand(id: "adblock.toggle", title: "Desactivar bloqueo de anuncios")
        let all = Palette.items(query: "", tabTitles: ["Docs"], moduleCommands: [command], language: .es)
        #expect(all.contains { $0.action == .module("adblock.toggle") })
        #expect(all.first?.action == .selectTab(0))
        let found = Palette.items(query: "bloqueo", tabTitles: [], moduleCommands: [command], language: .es)
        #expect(found.first?.action == .module("adblock.toggle"))
    }

    @Test("la orden de un módulo enseña su atajo, que es como se aprende el de una extensión sin abrir sus ajustes")
    func moduleCommandsShowTheirShortcut() {
        let command = ModuleCommand(id: "extension.command:bitwarden:autofill_login", title: "Bitwarden: Autofill", shortcut: "⇧⌘L")
        let found = Palette.items(query: "autofill", tabTitles: [], moduleCommands: [command], language: .es)
        #expect(found.first?.shortcut == "⇧⌘L")
        #expect(Palette.items(query: "x", tabTitles: [], moduleCommands: [ModuleCommand(id: "x", title: "x")], language: .es).first?.shortcut == "")
    }

    @Test("cerrar todas las sesiones y borrar lo que los sitios guardan se hace desde la paleta, porque no hay ventana de ajustes")
    func siteDataIsClearedFromThePalette() {
        #expect(Palette.items(query: "borrar cookies", tabTitles: [], language: .es).first?.action == .clearSiteData)
    }

    @Test("hacer de Nada el navegador por defecto se pide desde la paleta, sin ir a Ajustes del Sistema")
    func defaultBrowserIsSetFromThePalette() {
        #expect(Palette.items(query: "navegador por defecto", tabTitles: [], language: .es).first?.action == .makeDefaultBrowser)
    }

    @Test("los ajustes se abren desde la paleta además de con su atajo")
    func settingsAreReachableFromThePalette() {
        #expect(Palette.items(query: "ajustes", tabTitles: [], language: .es).first?.action == .openSettings)
    }

    @Test("buscar desde la paleta usa el buscador elegido")
    func paletteSearchUsesTheChosenEngine() {
        let items = Palette.items(query: "receta paella", tabTitles: [], searchEngine: .google, language: .es)
        #expect(items.last?.action == .open(URL(string: "https://www.google.com/search?q=receta%20paella")!))
    }

    @Test("cada ajuste muestra su valor actual para saber qué cambiará al pulsar intro")
    func settingsShowTheirCurrentValue() {
        let settings = [
            Setting(id: "search.engine", title: "Buscador", value: "DuckDuckGo"),
            Setting(id: "adblock.enabled", title: "Bloqueo de anuncios", value: "Activado"),
        ]
        let all = Palette.settingsItems(query: "", settings: settings, language: .es)
        #expect(all.prefix(2).map(\.shortcut) == ["DuckDuckGo", "Activado"])
        let found = Palette.settingsItems(query: "bloq", settings: settings, language: .es)
        #expect(found.map(\.action) == [.changeSetting("adblock.enabled")])
    }

    @Test("dividir la pestaña también se puede lanzar desde la paleta")
    func splitsAreReachableFromThePalette() {
        #expect(Palette.items(query: "dividir a la derecha", tabTitles: [], language: .es).first?.action == .split(.horizontal))
        #expect(Palette.items(query: "dividir abajo", tabTitles: [], language: .es).first?.action == .split(.vertical))
    }

    @Test("buscar en la página ofrece ir a la siguiente coincidencia con intro y a la anterior debajo")
    func findOffersNextAndPrevious() {
        #expect(Palette.findItems(query: "  ", language: .es).isEmpty)
        let items = Palette.findItems(query: "paella", language: .es)
        #expect(items.map(\.action) == [.find("paella", backwards: false), .find("paella", backwards: true)])
    }

    @Test("la raíz de los ajustes solo tiene los ajustes generales y la entrada a cada sección, para no enterrarlos entre atajos")
    func settingsRootStaysShort() {
        let settings = [Setting(id: "search.engine", title: "Buscador", value: "DuckDuckGo")]
        let root = Palette.settingsItems(query: "", settings: settings, language: .es)
        #expect(root.map(\.action) == [.changeSetting("search.engine"), .openSettingsSection(.shortcuts)])
        #expect(root.last?.shortcut == "›")
    }

    @Test("la sección de atajos se reparte en grupos, para no recorrer cuarenta filas buscando una")
    func shortcutsSectionIsSplitIntoGroups() {
        let items = Palette.settingsItems(query: "", settings: [], section: .shortcuts, language: .es)
        #expect(items.map(\.action) == [
            .editKeyBindings,
            .openSettingsSection(.shortcutGroup(.page)),
            .openSettingsSection(.shortcutGroup(.tabs)),
            .openSettingsSection(.shortcutGroup(.panes)),
            .openSettingsSection(.shortcutGroup(.window)),
        ])
        #expect(items.map(\.title).dropFirst() == ["Página", "Pestañas", "Paneles", "Ventana"])
    }

    @Test("cada grupo enseña sus órdenes con la tecla actual, y ninguna orden se queda sin grupo")
    func groupsListTheirShortcuts() {
        let bindings = KeyBindings(config: "keybind = ctrl+h=focus_left")
        let panes = Palette.settingsItems(query: "", settings: [], bindings: bindings, section: .shortcutGroup(.panes), language: .es)
        #expect(panes.first { $0.title == "Ir al panel de la izquierda" }?.shortcut == "⌃H")
        #expect(panes.contains { $0.title == "Recargar" } == false)
        let total = CommandGroup.allCases.map {
            Palette.settingsItems(query: "", settings: [], section: .shortcutGroup($0), language: .es).count
        }.reduce(0, +)
        #expect(total == Command.all.count)
    }

    @Test("escape sube un nivel cada vez hasta la raíz")
    func sectionsKnowTheirParent() {
        #expect(SettingsSection.shortcutGroup(.panes).parent == .shortcuts)
        #expect(SettingsSection.shortcuts.parent == nil)
        #expect(SettingsSection.shortcutGroup(.panes).path(.es) == "Ajustes › Atajos de teclado › Paneles")
    }

    @Test("buscar dentro de atajos encuentra una orden de cualquier grupo")
    func shortcutsSearchCrossesGroups() {
        let found = Palette.settingsItems(query: "igualar", settings: [], section: .shortcuts, language: .es)
        #expect(found.map(\.title) == ["Igualar paneles"])
    }

    @Test("buscar desde la raíz también encuentra atajos, sin tener que entrar antes en su sección")
    func rootSearchReachesIntoSections() {
        let found = Palette.settingsItems(query: "dividir abajo", settings: [], language: .es)
        #expect(found.map(\.title) == ["Dividir abajo"])
    }

    @Test("la lista se desplaza con la selección, así se llega a cualquier fila aunque no quepan todas")
    func listWindowFollowsTheSelection() {
        #expect(Palette.window(selected: 0, count: 30, size: 9) == 0..<9)
        #expect(Palette.window(selected: 12, count: 30, size: 9) == 8..<17)
        #expect(Palette.window(selected: 29, count: 30, size: 9) == 21..<30)
        #expect(Palette.window(selected: 2, count: 3, size: 9) == 0..<3)
    }

    @Test("solo las nueve primeras pestañas anuncian atajo porque no hay ⌘10")
    func onlyFirstNineTabsShowShortcut() {
        let items = Palette.items(query: "", tabTitles: Array(repeating: "t", count: 10), language: .es)
        #expect(items.first { $0.action == .selectTab(8) }?.shortcut == "⌘9")
        #expect(items.first { $0.action == .selectTab(9) }?.shortcut == "")
    }

    @Test("en inglés las órdenes se encuentran por su nombre en inglés, que es el que la persona ve")
    func commandsAreFoundByTheirEnglishName() {
        let items = Palette.items(query: "split", tabTitles: [], language: .en)
        #expect(items.map(\.title).contains("Split right"))
        #expect(items.map(\.action).contains(.split(.horizontal)))
    }

    @Test("en inglés la paleta ofrece abrir y buscar con comillas rectas")
    func openAndSearchAreOfferedInEnglish() {
        let items = Palette.items(query: "swift testing", tabTitles: [], language: .en)
        #expect(items.last?.title == "Search \"swift testing\"")
        #expect(Palette.items(query: "", tabTitles: ["Docs"], language: .en).first?.title == "Go to tab: Docs")
        #expect(SettingsSection.shortcutGroup(.panes).path(.en) == "Settings › Keyboard shortcuts › Panes")
    }

    @Test("una ventana privada se anuncia en el idioma de la persona, porque es lo único que la distingue de una normal")
    func privateWindowCaptionFollowsTheLanguage() {
        #expect(Strings.privateWindow == Text(en: "Private", es: "Privada"))
    }
}
