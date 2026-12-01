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
        let defaults = snapshot(config: Config.template, preferences: ["a": "1"])
        let stamped = Sync.stamp(SyncState(device: "B"), current: defaults, defaults: defaults, at: now)
        #expect(stamped.config?.modified == Sync.epoch)
        #expect(stamped.preferences["a"]?.modified == Sync.epoch)

        let edited = snapshot(config: "cmd+k = palette", preferences: ["a": "1"])
        let restamped = Sync.stamp(SyncState(device: "B"), current: edited, defaults: defaults, at: now)
        #expect(restamped.config?.modified == now)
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
}
