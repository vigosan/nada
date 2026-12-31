import Foundation
import NadaCore
import Testing
@testable import Nada

@Suite("El historial se guarda sin escribir más de la cuenta")
@MainActor
struct LibraryTests {
    private let folder = FileManager.default.temporaryDirectory.appending(path: "nada-tests-\(UUID().uuidString)")
    private let page = URL(string: "https://chat.example/")!

    @Test("una web que cambia su título sin parar no reescribe la sincronización, pero su último título se recuerda")
    func titleChangesDoNotSync() {
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = Library(folder: folder)
        var changes = 0
        library.onChange = { changes += 1 }
        for index in 0..<20 {
            library.recordVisit(url: page, title: "(\(index)) Mensajes", at: Date(), newVisit: index == 0)
        }
        #expect(changes == 1)
        #expect(library.history.entries.map(\.title) == ["(19) Mensajes"])
    }

    @Test("navegar deprisa no aplaza el guardado una y otra vez hasta perderlo")
    func steadyBrowsingIsSaved() async throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let library = Library(folder: folder, saveDelay: 0.3)
        for index in 0..<16 {
            library.recordVisit(url: page.appending(path: "\(index)"), title: "Página", at: Date(), newVisit: true)
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(FileManager.default.fileExists(atPath: folder.appending(path: "history.json").path))
    }
}
