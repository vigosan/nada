import Foundation
import NadaCore
import Testing
import WebKit
@testable import Nada

@Suite("Una extensión se actualiza sin ganar permisos a escondidas")
@MainActor
struct ExtensionUpdatesTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "nada-tests-\(UUID().uuidString)")
    private let identifier = "nngceckbapebfimnlniiiahkandclblb"

    private func write(_ version: String, _ access: String = "", in place: String) throws -> URL {
        let folder = folder.appending(path: place).appending(path: identifier)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try #"{"manifest_version":3,"name":"Caja","version":"\#(version)"\#(access)}"#
            .write(to: folder.appending(path: "manifest.json"), atomically: true, encoding: .utf8)
        return folder
    }

    private func apply() {
        ExtensionUpdates.apply(from: folder.appending(path: "nuevas"), to: folder.appending(path: "puestas"))
    }

    @Test("la versión descargada se estrena al arrancar y no queda copia por medio")
    func stagedVersionIsInstalled() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let installed = try write("1.0", in: "puestas")
        let staged = try write("1.1", in: "nuevas")
        apply()
        #expect(ExtensionUpdates.version(of: installed) == "1.1")
        #expect(!FileManager.default.fileExists(atPath: staged.path))
    }

    @Test("una descarga vieja no pisa lo que se instaló después, ni resucita una extensión quitada")
    func staleDownloadsAreDiscarded() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let installed = try write("2.0", in: "puestas")
        let staged = try write("1.1", in: "nuevas")
        apply()
        #expect(ExtensionUpdates.version(of: installed) == "2.0")
        #expect(!FileManager.default.fileExists(atPath: staged.path))
        try FileManager.default.removeItem(at: installed)
        _ = try write("3.0", in: "nuevas")
        apply()
        #expect(!FileManager.default.fileExists(atPath: installed.path))
    }

    @Test("solo se avisa de los permisos que la versión puesta no tenía")
    func onlyNewAccessIsReported() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let old = try await WKWebExtension(resourceBaseURL: write("1", #","permissions":["storage"],"host_permissions":["https://*.banco.es/*"]"#, in: "a"))
        let same = try await WKWebExtension(resourceBaseURL: write("2", #","permissions":["storage"],"host_permissions":["https://www.banco.es/*"]"#, in: "b"))
        let more = try await WKWebExtension(resourceBaseURL: write("3", #","permissions":["storage","cookies"],"host_permissions":["*://*/*"]"#, in: "c"))
        #expect(ExtensionUpdates.newAccess(in: same, over: old).isEmpty)
        #expect(ExtensionUpdates.newAccess(in: more, over: old) == ["cookies", "*://*/*"])
    }
}
