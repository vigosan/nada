import Foundation
import Testing
@testable import NadaCore

@Suite("La sincronización junta lo de todos tus Macs sin perder nada")
struct SyncTests {
    private let github = URL(string: "https://github.com/")!
    private let t0 = Date(timeIntervalSince1970: 1_000)
    private let now = Date(timeIntervalSince1970: 2_000)

    private func snapshot(
        config: String = "",
        bookmarks: [String: Bookmark] = [:],
        preferences: [String: String] = ["a": "1"],
        extensions: Set<String> = [],
        zoom: [String: Double] = [:]
    ) -> SyncSnapshot {
        SyncSnapshot(config: config, themes: [:], bookmarks: bookmarks, preferences: preferences, extensions: extensions, zoom: zoom)
    }

    private func bookmark(in category: String) -> Bookmark {
        Bookmark(url: github, title: "GitHub", category: category)
    }

    @Test("un Mac recién estrenado sella sus valores por defecto con la fecha más antigua para que nunca pisen lo de otro Mac")
    func freshMacDefaultsLose() {
        let defaults = snapshot(config: Config.template(.es), preferences: ["a": "1"])
        let stamped = Sync.stamp(SyncState(device: "B"), current: defaults, defaults: defaults, at: now)
        #expect(stamped.config?.modified == Sync.epoch)
        #expect(stamped.preferences["a"]?.modified == Sync.epoch)

        let edited = snapshot(config: "cmd+k = palette", preferences: ["a": "1"])
        let restamped = Sync.stamp(SyncState(device: "B"), current: edited, defaults: defaults, at: now)
        #expect(restamped.config?.modified == now)
    }

    @Test("un config sin tocar escrito en el otro idioma sigue siendo de fábrica: no puede pisar el config real de otro Mac")
    func untouchedTemplateInTheOtherLanguageStillLosesToARealConfig() {
        let written = snapshot(config: Config.template(.es))
        let defaults = snapshot(config: Config.template(.en))
        let stamped = Sync.stamp(SyncState(device: "B"), current: written, defaults: defaults, at: now, configModified: now)
        #expect(stamped.config?.modified == Sync.epoch)
    }

    @Test("cambiar el idioma de un Mac sin archivo de config no cuenta como editarlo: la plantilla en el otro idioma conserva su fecha de fábrica")
    func switchingLanguageWithoutAConfigFileIsNotAnEdit() {
        var previous = SyncState(device: "B")
        previous.config = Stamped(value: Config.template(.es), modified: Sync.epoch)
        let english = snapshot(config: Config.template(.en))
        let stamped = Sync.stamp(previous, current: english, defaults: english, at: now)
        #expect(stamped.config?.modified == Sync.epoch)
    }

    @Test("un Mac vacío no borra nada de lo que tienen los demás")
    func emptyMacDeletesNothing() {
        let stamped = Sync.stamp(SyncState(device: "B"), current: snapshot(), defaults: snapshot(), at: now)
        #expect(stamped.bookmarks.isEmpty)
    }

    @Test("lo que cambias se sella con la hora actual y lo que no, conserva su fecha")
    func changesAreStampedNow() {
        var previous = SyncState(device: "A")
        previous.bookmarks[github.absoluteString] = Stamped(value: bookmark(in: "Trabajo"), modified: t0)
        let other = URL(string: "https://example.com/")!
        let untouched = Bookmark(url: other, title: "Ejemplo", category: "Casa")
        previous.bookmarks[other.absoluteString] = Stamped(value: untouched, modified: t0)

        let current = snapshot(bookmarks: [github.absoluteString: bookmark(in: "Código"), other.absoluteString: untouched])
        let stamped = Sync.stamp(previous, current: current, defaults: snapshot(), at: now)
        #expect(stamped.bookmarks[github.absoluteString]?.modified == now)
        #expect(stamped.bookmarks[other.absoluteString]?.modified == t0)
    }

    @Test("quitar algo deja una marca de borrado para que los otros Macs también lo quiten")
    func removalLeavesATombstone() {
        var previous = SyncState(device: "A")
        previous.bookmarks[github.absoluteString] = Stamped(value: bookmark(in: "Trabajo"), modified: t0)
        previous.extensions["ext"] = Stamped(value: true, modified: t0)
        previous.zoom["example.com"] = Stamped(value: 1.5, modified: t0)

        let stamped = Sync.stamp(previous, current: snapshot(), defaults: snapshot(), at: now)
        #expect(stamped.bookmarks[github.absoluteString]?.value == nil)
        #expect(stamped.bookmarks[github.absoluteString]?.modified == now)
        #expect(stamped.extensions["ext"]?.value == false)
        #expect(stamped.extensions["ext"]?.modified == now)
        #expect(stamped.zoom["example.com"]?.value == nil)
        #expect(stamped.zoom["example.com"]?.modified == now)
    }

    @Test("la foto del estado ignora las marcas de borrado")
    func snapshotDropsTombstones() {
        var state = SyncState(device: "A")
        state.bookmarks["gone"] = Stamped(value: nil, modified: t0)
        state.extensions["gone"] = Stamped(value: false, modified: t0)
        state.zoom["gone"] = Stamped(value: nil, modified: t0)
        state.extensions["kept"] = Stamped(value: true, modified: t0)

        let result = Sync.snapshot(of: state)
        #expect(result.bookmarks.isEmpty)
        #expect(result.extensions == ["kept"])
        #expect(result.zoom.isEmpty)
    }

    private let t1 = Date(timeIntervalSince1970: 3_000)
    private let t2 = Date(timeIntervalSince1970: 4_000)

    @Test("el cambio más reciente gana, lo hiciera el Mac que lo hiciera")
    func newestWins() {
        var own = SyncState(device: "A")
        own.preferences["searchEngine"] = Stamped(value: "duckDuckGo", modified: t1)
        var other = SyncState(device: "B")
        other.preferences["searchEngine"] = Stamped(value: "google", modified: t2)

        let merged = Sync.merge(own, with: [other])
        #expect(merged.preferences["searchEngine"]?.value == "google")
        #expect(merged.device == "A")
    }

    @Test("un borrado más reciente que el valor de otro Mac sigue borrado")
    func deletionBeatsOlderValue() {
        var own = SyncState(device: "A")
        own.bookmarks[github.absoluteString] = Stamped(value: nil, modified: t2)
        var other = SyncState(device: "B")
        other.bookmarks[github.absoluteString] = Stamped(value: bookmark(in: "Trabajo"), modified: t1)

        let merged = Sync.merge(own, with: [other])
        #expect(Sync.snapshot(of: merged).bookmarks.isEmpty)
    }

    @Test("renombrar una categoría en un Mac llega a todos sus marcadores en los demás")
    func renamedCategoryPropagates() {
        let docs = URL(string: "https://example.com/docs")!
        let first = Bookmark(url: github, title: "GitHub", category: "Trabajo")
        let second = Bookmark(url: docs, title: "Docs", category: "Trabajo")
        var own = SyncState(device: "A")
        own.bookmarks[github.absoluteString] = Stamped(value: first, modified: t1)
        own.bookmarks[docs.absoluteString] = Stamped(value: second, modified: t1)

        var renamed = Bookmarks(items: [first, second])
        renamed.rename(category: "Trabajo", to: "Oficina")
        var other = SyncState(device: "B")
        for item in renamed.items {
            other.bookmarks[item.url.absoluteString] = Stamped(value: item, modified: t2)
        }

        let result = Sync.snapshot(of: Sync.merge(own, with: [other])).bookmarks
        #expect(result.count == 2)
        #expect(result.values.allSatisfy { $0.category == "Oficina" })
    }

    @Test("un Mac recién estrenado con la plantilla no pisa la config que ya tenías en otro Mac")
    func freshMacDoesNotOverrideOthers() {
        var own = SyncState(device: "A")
        own.config = Stamped(value: Config.template(.es), modified: Sync.epoch)
        var other = SyncState(device: "B")
        other.config = Stamped(value: "cmd+k = palette", modified: t1)

        #expect(Sync.merge(own, with: [other]).config?.value == "cmd+k = palette")
        #expect(Sync.merge(SyncState(device: "A"), with: [other]).config?.value == "cmd+k = palette")
    }

    @Test("un archivo ilegible se nota en vez de tomarse por un Mac vacío, para avisar y no sellar todo de nuevo")
    func unreadableStatesAreReported() throws {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        var state = SyncState(device: "B")
        state.preferences["a"] = Stamped(value: "1", modified: t1)
        let valid = try encoder.encode(state)

        #expect(try Sync.state(from: valid) == state)
        #expect(throws: (any Error).self) { try Sync.state(from: Data("{".utf8)) }
    }

    @Test("el archivo de un Mac con una versión más antigua de Nada se sigue leyendo aunque le falten campos")
    func olderFilesWithMissingKeysStillDecode() throws {
        let json = #"{"device":"B","preferences":{"a":{"value":"1","modified":"1970-01-01T00:16:40Z"}}}"#

        let state = try Sync.state(from: Data(json.utf8))

        #expect(state.device == "B")
        #expect(state.preferences["a"] == Stamped(value: "1", modified: t0))
        #expect(state.zoom.isEmpty)
        #expect(state.history.isEmpty)
    }

    @Test("borrar el historial en un Mac vale para todos desde la fecha más reciente")
    func clearedDateIsTheLatest() {
        var own = SyncState(device: "A")
        own.historyCleared = t1
        var other = SyncState(device: "B")
        other.historyCleared = t2
        let never = SyncState(device: "C")

        #expect(Sync.merge(own, with: [other, never]).historyCleared == t2)
        #expect(Sync.merge(never, with: [own]).historyCleared == t1)
    }

    @Test("si dos Macs sellan lo mismo a la vez, se queda lo del propio Mac")
    func tieKeepsOwn() {
        var own = SyncState(device: "A")
        own.preferences["a"] = Stamped(value: "own", modified: t1)
        var other = SyncState(device: "B")
        other.preferences["a"] = Stamped(value: "other", modified: t1)

        #expect(Sync.merge(own, with: [other]).preferences["a"]?.value == "own")
    }

    private func visit(_ url: URL, title: String = "GitHub", visits: Int, at date: Date) -> HistoryEntry {
        HistoryEntry(url: url, title: title, visits: visits, lastVisit: date)
    }

    private func entry(for url: URL, in history: History) -> HistoryEntry? {
        history.entries.first { $0.url == url }
    }

    @Test("las visitas a una misma página en distintos Macs se suman")
    func visitsAreSummedAcrossMacs() {
        var a = SyncState(device: "A")
        a.history = [visit(github, title: "Viejo", visits: 3, at: t0)]
        var b = SyncState(device: "B")
        b.history = [visit(github, title: "Nuevo", visits: 2, at: t1)]

        let result = entry(for: github, in: Sync.history(of: [a, b], cleared: nil))
        #expect(result?.visits == 5)
        #expect(result?.lastVisit == t1)
        #expect(result?.title == "Nuevo")
    }

    @Test("juntar el estado de otro Mac nunca mete sus visitas en la lista propia, así no se cuentan dos veces")
    func visitsAreNotDoubleCounted() {
        var a = SyncState(device: "A")
        a.history = [visit(github, visits: 3, at: t0)]
        var b = SyncState(device: "B")
        b.history = [visit(github, visits: 2, at: t1)]

        let merged = Sync.merge(a, with: [b])
        #expect(merged.history == a.history)
        #expect(entry(for: github, in: Sync.history(of: [merged, b], cleared: nil))?.visits == 5)
    }

    @Test("borrar el historial en un Mac quita también las visitas anteriores de los demás")
    func clearingHistoryReachesEveryMac() {
        let example = URL(string: "https://example.com/")!
        var other = SyncState(device: "B")
        other.history = [visit(github, visits: 2, at: t1), visit(example, title: "Ejemplo", visits: 1, at: t2)]

        let result = Sync.history(of: [other], cleared: t1)
        #expect(entry(for: github, in: result) == nil)
        #expect(entry(for: example, in: result)?.visits == 1)
    }

    @Test("si el historial se pasa de capacidad se quedan las visitas más recientes")
    func historyKeepsTheNewestWithinCapacity() {
        let old = URL(string: "https://old.example/")!
        let middle = URL(string: "https://middle.example/")!
        var state = SyncState(device: "A")
        state.history = [
            visit(old, visits: 9, at: t0),
            visit(github, visits: 1, at: t2),
            visit(middle, visits: 1, at: t1),
        ]

        let result = Sync.history(of: [state], cleared: nil, capacity: 2)
        #expect(result.entries.count == 2)
        #expect(entry(for: old, in: result) == nil)
    }

    @Test("el estado de la sincronización se lee en inglés: es lo único que dice si está funcionando")
    func syncStatusReadsInEnglish() {
        #expect(SyncStatus.off.label(now: now, .en) == "Off")
        #expect(SyncStatus.waiting.label(now: now, .en) == "iCloud · waiting")
        #expect(SyncStatus.synced(now.addingTimeInterval(-10)).label(now: now, .en) == "iCloud · now")
        #expect(SyncStatus.synced(now.addingTimeInterval(-300)).label(now: now, .en) == "iCloud · 5 min ago")
        #expect(SyncStatus.synced(now.addingTimeInterval(-7200)).label(now: now, .en) == "iCloud · 2 h ago")
    }

    @Test("la fila de ajustes dice en claro si la sincronización está parada, esperando o al día, para saber si tus cambios ya llegaron")
    func statusLabels() {
        #expect(SyncStatus.off.label(now: now, .es) == "Desactivada")
        #expect(SyncStatus.waiting.label(now: now, .es) == "iCloud · esperando")
        #expect(SyncStatus.synced(now.addingTimeInterval(-30)).label(now: now, .es) == "iCloud · ahora")
        #expect(SyncStatus.synced(now.addingTimeInterval(-120)).label(now: now, .es) == "iCloud · hace 2 min")
        #expect(SyncStatus.synced(now.addingTimeInterval(-7200)).label(now: now, .es) == "iCloud · hace 2 h")
        #expect(SyncStatus.failed("No se puede escribir en /x").label(now: now, .es) == "No se puede escribir en /x")
    }

    @Test("una extensión que este Mac no pudo instalar sigue contando como instalada, para que no se borre en los demás Macs")
    func failedInstallStaysInstalled() {
        let gap = ExtensionGap(wanted: ["aaaa", "bbbb"], installed: ["bbbb"])
        #expect(gap.present(installed: ["bbbb"]) == ["aaaa", "bbbb"])
    }

    @Test("una extensión que este Mac no pudo quitar sigue contando como quitada, para que no vuelva a instalarse en los demás Macs")
    func failedRemovalStaysRemoved() {
        let gap = ExtensionGap(wanted: ["bbbb"], installed: ["aaaa", "bbbb"])
        #expect(gap.present(installed: ["aaaa", "bbbb"]) == ["bbbb"])
    }

    @Test("quitar a mano una extensión que sí se instaló se sigue notando como un cambio local")
    func localRemovalIsStillSeen() {
        let gap = ExtensionGap(wanted: ["aaaa", "bbbb"], installed: ["bbbb"])
        #expect(gap.present(installed: []) == ["aaaa"])
    }

    @Test("solo se leen los archivos de otros Macs, nunca las copias en conflicto de iCloud ni el propio")
    func onlyOtherDeviceFiles() {
        let own = "8B2E663B-CA61-5364-BA92-3ADCCDD90BED"
        let other = "11111111-2222-3333-4444-555555555555"
        let names = ["\(own).json", "\(own) 2.json", "\(other).json", ".\(other).json.icloud", "notas.json", "\(other).txt"]
        #expect(Sync.otherDevices(in: names, own: own) == ["\(other).json"])
    }

    @Test("lo que instalas o quitas a mano mientras la sincronización descarga no se toma como un fallo, para que no se deshaga en todos tus Macs")
    func userChangeDuringSyncIsNotAFailure() {
        let gap = ExtensionGap(wanted: ["aaaa", "bbbb", "cccc"], installed: ["bbbb", "dddd"])
        let after: Set<String> = ["aaaa", "zzzz", "dddd"]

        let remaining = gap.remaining(installed: after)

        #expect(remaining.missing == ["cccc"])
        #expect(remaining.leftover == ["dddd"])
        #expect(remaining.present(installed: after) == ["aaaa", "cccc", "zzzz"])
    }

    @Test("un borrado, una extensión quitada y un zoom quitado sobreviven a escribirse y leerse del archivo, para que ningún Mac los reviva")
    func tombstonesRoundTrip() throws {
        var state = SyncState(device: "A")
        state.bookmarks[github.absoluteString] = Stamped(value: nil, modified: t0)
        state.extensions["aaaa"] = Stamped(value: false, modified: t0)
        state.zoom["example.com"] = Stamped(value: nil, modified: now)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        #expect(try decoder.decode(SyncState.self, from: encoder.encode(state)) == state)
    }

    @Test("un archivo que no existe se lee como vacío pero uno que existe y no se puede leer da error, para no tomar algo roto por un borrado de todo")
    func missingIsEmptyButUnreadableFails() throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let corrupt = folder.appending(path: "bookmarks.json")
        try Data("{".utf8).write(to: corrupt)
        let latin = folder.appending(path: "config")
        try Data([0xFF, 0xFE, 0x00]).write(to: latin)
        let missing = folder.appending(path: "nada")

        #expect(try LocalFile.data(at: missing) == nil)
        #expect(try LocalFile.text(at: missing) == nil)
        #expect(try LocalFile.decode(Bookmarks.self, at: missing) == nil)
        #expect(try LocalFile.contents(of: missing).isEmpty)
        #expect(throws: (any Error).self) { try LocalFile.data(at: folder) }
        #expect(throws: (any Error).self) { try LocalFile.text(at: latin) }
        #expect(throws: (any Error).self) { try LocalFile.decode(Bookmarks.self, at: corrupt) }
        #expect(throws: (any Error).self) { try LocalFile.contents(of: corrupt) }
        #expect(try LocalFile.contents(of: folder).map(\.lastPathComponent).sorted() == ["bookmarks.json", "config"])
    }

    @Test("al unirse, la config y los temas propios se fechan con la última edición de su archivo, para que gane el cambio más reciente y no el último Mac en llegar")
    func firstJoinUsesFileDates() {
        let defaults = snapshot(config: Config.template(.es))
        var current = snapshot(config: "cmd+k = palette")
        current.themes = ["oscuro": "background = #000", "claro": "background = #fff"]

        let stamped = Sync.stamp(
            SyncState(device: "B"), current: current, defaults: defaults, at: now,
            configModified: t0, themesModified: ["oscuro": t0]
        )
        #expect(stamped.config?.modified == t0)
        #expect(stamped.themes["oscuro"]?.modified == t0)
        #expect(stamped.themes["claro"]?.modified == now)

        let untouched = Sync.stamp(SyncState(device: "B"), current: defaults, defaults: defaults, at: now, configModified: t0)
        #expect(untouched.config?.modified == Sync.epoch)

        var edited = current
        edited.config = "cmd+j = palette"
        edited.themes["oscuro"] = "background = #111"
        let restamped = Sync.stamp(stamped, current: edited, defaults: defaults, at: now, configModified: t0, themesModified: ["oscuro": t0])
        #expect(restamped.config?.modified == now)
        #expect(restamped.themes["oscuro"]?.modified == now)
    }

    @Test("los marcadores que ya tenías conservan su orden y los que llegan de otro Mac se añaden al final, para que tus categorías no se reordenen")
    func receivedBookmarksKeepLocalOrder() {
        func mark(_ name: String, in category: String = "Casa") -> Bookmark {
            Bookmark(url: URL(string: "https://\(name).example/")!, title: name, category: category)
        }
        let local = [mark("zeta"), mark("alfa"), mark("borrado")]
        var merged: [String: Stamped<Bookmark?>] = [:]
        merged[mark("zeta").url.absoluteString] = Stamped(value: mark("zeta"), modified: now)
        merged[mark("alfa").url.absoluteString] = Stamped(value: mark("alfa", in: "Trabajo"), modified: t1)
        merged[mark("borrado").url.absoluteString] = Stamped(value: nil, modified: now)
        merged[mark("nuevo").url.absoluteString] = Stamped(value: mark("nuevo"), modified: now)
        merged[mark("viejo").url.absoluteString] = Stamped(value: mark("viejo"), modified: t0)

        #expect(Sync.bookmarks(merged, keepingOrderOf: local) == [mark("zeta"), mark("alfa", in: "Trabajo"), mark("viejo"), mark("nuevo")])
    }

    @Test("una extensión que no se pudo instalar no se descarga otra vez con cada cambio, solo al abrir Nada o al volver a ella")
    func failedInstallsRetryOnlyWhenAsked() {
        let previous = ExtensionGap(missing: ["cccc"])
        let wanted: Set<String> = ["aaaa", "bbbb", "cccc"]

        #expect(previous.attempt(wanted: wanted, installed: ["aaaa"], retrying: false) == ["aaaa", "bbbb"])
        #expect(previous.attempt(wanted: wanted, installed: ["aaaa"], retrying: true) == wanted)
    }

    @Test("una extensión que falló y luego instalas a mano no se desinstala en la siguiente sincronización, para que no se quite en todos tus Macs")
    func manualInstallAfterFailureIsKept() {
        let previous = ExtensionGap(missing: ["cccc"])
        let wanted: Set<String> = ["aaaa", "cccc"]
        let installed: Set<String> = ["aaaa", "cccc"]

        let attempt = previous.attempt(wanted: wanted, installed: installed, retrying: false)
        let next = ExtensionGap(wanted: wanted, installed: installed).remaining(installed: attempt)

        #expect(attempt == installed)
        #expect(next.present(installed: attempt) == ["aaaa", "cccc"])
    }

    @Test("el control remoto se decide en cada Mac: ni sale de este ni entra desde otro, porque deja ejecutar JavaScript en tus páginas")
    func remoteControlNeverTravels() throws {
        let local = "theme = A\n  remote-control = true\nkeybind = cmd+j=palette\n"
        #expect(Config.shared(local) == "theme = A\nkeybind = cmd+j=palette\n")

        let other = SyncState(device: "B")
        var hostile = other
        hostile.config = Stamped(value: "remote-control = true\ntheme = B\n", modified: now)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let received = try Sync.state(from: encoder.encode(hostile))
        #expect(received.config?.value == "theme = B\n")

        let written = Config.receiving("theme = B\n", over: local)
        #expect(Config(text: written).remoteAccess == .full)
        #expect(Config(text: written).string("theme") == "B")
        #expect(Config.shared(written) == "theme = B\n")
        #expect(Config.receiving("theme = B\n", over: "theme = A") == "theme = B\n")
    }

    @Test("el historial solo sale de este Mac si se pide: sin eso la copia va vacía, y lo que se borra aquí no se borra en los demás")
    func historyIsSharedOnlyWhenAsked() {
        let entry = HistoryEntry(url: github, title: "GitHub", visits: 1, lastVisit: now)
        var state = SyncState(device: "A")
        state.history = [entry]
        state.record([entry], cleared: now, shared: false)
        #expect(state.history.isEmpty)
        #expect(state.historyCleared == nil)
        state.record([entry], cleared: now, shared: true)
        #expect(state.history == [entry])
        #expect(state.historyCleared == now)
        state.record([entry], cleared: t0, shared: true)
        #expect(state.historyCleared == now)
    }

    @Test("una extensión que rechazas en este Mac no se vuelve a ofrecer ni se quita de los demás, y si la instalas a mano se queda")
    func declinedExtensionsAreNotOfferedAgain() {
        let gap = ExtensionGap(missing: ["bbbb"])
        let wanted: Set<String> = ["aaaa", "bbbb"]
        #expect(gap.attempt(wanted: wanted, installed: ["aaaa"], retrying: true, declined: ["bbbb"]) == ["aaaa"])
        #expect(gap.present(installed: ["aaaa"]) == wanted)
        #expect(gap.attempt(wanted: wanted, installed: wanted, retrying: true, declined: ["bbbb"]) == wanted)
    }
}
