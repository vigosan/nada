import Foundation
import Testing
@testable import NadaCore

@Suite("Las listas de anuncios cambian cada día: Nada las renueva sola en vez de quedarse con las de su versión")
struct FilterUpdateTests {
    private let now = Date(timeIntervalSince1970: 1_000_000)

    @Test("sin ninguna descarga previa toca renovar ya")
    func firstLaunchIsDue() {
        #expect(FilterUpdate.isDue(lastUpdate: nil, now: now))
    }

    @Test("una vez al día: más a menudo gasta datos para nada, menos deja pasar anuncios nuevos")
    func dailyCadence() {
        #expect(!FilterUpdate.isDue(lastUpdate: now.addingTimeInterval(-23 * 3600), now: now))
        #expect(FilterUpdate.isDue(lastUpdate: now.addingTimeInterval(-25 * 3600), now: now))
    }
}

@Suite("Renovar las listas no puede dejar a Nada sin ellas", .serialized)
struct FilterInstallTests {
    private let root = FileManager.default.temporaryDirectory.appending(path: "filter-install-\(UUID().uuidString)")

    private func archive(_ files: [String: String]) throws -> URL {
        let source = root.appending(path: "source")
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        for (name, text) in files { try text.write(to: source.appending(path: name), atomically: true, encoding: .utf8) }
        let zip = root.appending(path: "filters.zip")
        let ditto = Process()
        ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        ditto.arguments = ["-c", "-k", source.path, zip.path]
        try ditto.run()
        ditto.waitUntilExit()
        return zip
    }

    private func installed() throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: root.appending(path: "filters").path).sorted()
    }

    private func installOld() throws {
        let filters = root.appending(path: "filters")
        try FileManager.default.createDirectory(at: filters, withIntermediateDirectories: true)
        try "[]".write(to: filters.appending(path: "old-0.json"), atomically: true, encoding: .utf8)
    }

    @Test("las listas nuevas sustituyen del todo a las viejas, para que no quede una lista que ya no existe")
    func replacesTheOldLists() throws {
        try installOld()
        try FilterUpdate.install(try archive(["easylist-0.json": "[]", "easylist-1.json": "[]"]), into: root.appending(path: "filters"))
        #expect(try installed() == ["easylist-0.json", "easylist-1.json"])
    }

    @Test("la primera vez crea la carpeta, porque hasta entonces Nada usa las que trae dentro")
    func createsTheFolder() throws {
        try FilterUpdate.install(try archive(["easylist-0.json": "[]"]), into: root.appending(path: "filters"))
        #expect(try installed() == ["easylist-0.json"])
    }

    @Test("una descarga sin reglas, como una página de error, se descarta y se quedan las de antes")
    func keepsTheOldListsWhenTheDownloadIsBroken() throws {
        try installOld()
        #expect(throws: FilterArchiveError.self) {
            try FilterUpdate.install(try archive(["error.html": "Not Found"]), into: root.appending(path: "filters"))
        }
        #expect(try installed() == ["old-0.json"])
    }

    @Test("un archivo que no es un zip también se descarta sin tocar nada")
    func keepsTheOldListsWhenTheDownloadIsNotAZip() throws {
        try installOld()
        let page = root.appending(path: "filters.zip")
        try "Not Found".write(to: page, atomically: true, encoding: .utf8)
        #expect(throws: FilterArchiveError.self) { try FilterUpdate.install(page, into: root.appending(path: "filters")) }
        #expect(try installed() == ["old-0.json"])
    }
}
