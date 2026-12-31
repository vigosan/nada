import AppKit
import NadaCore
import Testing
@testable import Nada

@Suite("La paleta también se usa con el ratón")
@MainActor
struct PaletteViewTests {
    @Test("hacer clic en una fila ejecuta esa fila, no la que estaba elegida con el teclado")
    func clickingRunsTheRow() throws {
        _ = NSApplication.shared
        let palette = PaletteView()
        var ran: [PaletteAction] = []
        palette.itemsForQuery = { _ in
            [PaletteItem(title: "uno", shortcut: "", action: .newTab), PaletteItem(title: "dos", shortcut: "", action: .reload)]
        }
        palette.onRun = { ran.append($0) }
        palette.open(prefill: "", placeholder: "")
        palette.click(row: 1)
        #expect(ran == [.reload])
        palette.click(row: 5)
        #expect(ran.count == 1)
    }
}
