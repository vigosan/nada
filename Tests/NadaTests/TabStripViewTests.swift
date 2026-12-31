import AppKit
import NadaCore
import Testing
@testable import Nada

@Suite("La franja y la paleta se entienden sin verlas y no deforman la ventana", .serialized)
@MainActor
struct TabStripViewTests {
    private func strip(_ count: Int, active: Int, width: CGFloat) -> TabStripView {
        _ = NSApplication.shared
        let strip = TabStripView(frame: NSRect(x: 0, y: 0, width: width, height: 28))
        strip.update(tabs: (0..<count).map { TabStripView.Item(title: "Pestaña \($0)", detail: "https://sitio.example/\($0)") }, active: active)
        strip.layoutSubtreeIfNeeded()
        return strip
    }

    private func rows(_ view: NSView) -> [RowView] {
        view.subviews.flatMap { ($0 as? RowView).map { [$0] } ?? rows($0) }
    }

    @Test("abrir cincuenta pestañas no ensancha la ventana")
    func manyTabsKeepTheWindowSize() {
        let lab = Lab()
        lab.browser.window.setContentSize(NSSize(width: 900, height: 500))
        for _ in 0..<50 { lab.browser.run(.newTab) }
        lab.browser.window.layoutIfNeeded()
        #expect(lab.browser.window.frame.width == 900)
    }

    @Test("VoiceOver sabe que son pestañas, cuál está elegida, y puede pulsarlas")
    func tabsAreAccessible() throws {
        let strip = strip(3, active: 1, width: 900)
        var selected: [Int] = []
        strip.onSelect = { selected.append($0) }
        #expect(strip.accessibilityRole() == .tabGroup)
        let tabs = rows(strip)
        #expect(tabs.map { $0.accessibilityLabel() } == ["Pestaña 0", "Pestaña 1", "Pestaña 2"])
        #expect(tabs.map { $0.accessibilityRole() } == [.radioButton, .radioButton, .radioButton])
        #expect(tabs.map { $0.accessibilitySubrole() } == [.tabButtonSubrole, .tabButtonSubrole, .tabButtonSubrole])
        #expect(tabs.map { $0.accessibilityValue() as? Bool } == [false, true, false])
        #expect(tabs[2].accessibilityPerformPress())
        #expect(selected == [2])
        #expect(tabs[0].toolTip == "Pestaña 0\nhttps://sitio.example/0")
    }

    @Test("elegir una pestaña acierta aunque la franja no empiece por la primera, y el resumen abre la paleta")
    func clicksReachTheRightTab() throws {
        let strip = strip(50, active: 30, width: 900)
        var selected: [Int] = []
        var asked = 0
        strip.onSelect = { selected.append($0) }
        strip.onMore = { asked += 1 }
        let tabs = rows(strip)
        let last = try #require(tabs.last)
        #expect(last.accessibilityLabel() == Strings.moreTabs(50 - (tabs.count - 1))[appLanguage])
        #expect(tabs[0].accessibilityPerformPress())
        #expect(selected.map { "Pestaña \($0)" } == [tabs[0].accessibilityLabel()])
        #expect(last.accessibilityPerformPress())
        #expect(asked == 1)
    }

    @Test("el número de pestañas que no caben se lee entero")
    func summaryIsNotTruncated() throws {
        let more = try #require(rows(strip(120, active: 60, width: 900)).last)
        more.layoutSubtreeIfNeeded()
        let label = try #require(more.subviews.compactMap { $0 as? NSTextField }.first { !$0.stringValue.isEmpty })
        #expect(label.stringValue.hasPrefix("+1"))
        #expect(label.frame.width >= label.intrinsicContentSize.width)
    }

    @Test("la paleta pone su propio fondo, para que una página blanca no se coma el texto en el tema oscuro")
    func paletteHasItsOwnBackground() throws {
        _ = NSApplication.shared
        let palette = PaletteView()
        palette.restyle()
        let background = try #require(palette.subviews.first?.layer?.backgroundColor)
        #expect(background.alpha >= 0.9)
    }

    @Test("las filas de la paleta dicen su texto y su atajo, y se pueden pulsar")
    func paletteRowsAreAccessible() throws {
        _ = NSApplication.shared
        let palette = PaletteView()
        var ran: [PaletteAction] = []
        palette.itemsForQuery = { _ in [PaletteItem(title: "Recargar", shortcut: "⌘R", action: .reload), PaletteItem(title: "Atrás", shortcut: "", action: .back)] }
        palette.onRun = { ran.append($0) }
        palette.open(prefill: "", placeholder: "")
        let found = rows(palette)
        #expect(found.map { $0.accessibilityLabel() } == ["Recargar, ⌘R", "Atrás"])
        #expect(found.map { $0.isAccessibilitySelected() } == [true, false])
        #expect(found[1].accessibilityPerformPress())
        #expect(ran == [.back])
    }
}
