import Testing
@testable import NadaCore

@Suite("La franja enseña lo que cabe: con cincuenta pestañas también se lee dónde estás")
struct TabStripTests {
    @Test("si caben todas se reparten el ancho por igual y enseñan su atajo")
    func fewTabsShareTheWidth() {
        let strip = TabStrip(count: 4, active: 1, width: 1000)
        #expect(strip.visible == 0..<4)
        #expect(strip.hidden == 0)
        #expect(strip.widths == [250, 250, 250, 250])
        #expect(strip.showsShortcuts)
    }

    @Test("cuando se estrechan, la activa conserva sitio para su título y los atajos dejan paso a los títulos")
    func activeTabKeepsItsWidth() {
        let strip = TabStrip(count: 9, active: 3, width: 1000)
        #expect(strip.visible == 0..<9)
        #expect(strip.widths[3] == TabStrip.activeWidth)
        #expect(abs(strip.widths.reduce(0, +) - 1000) < 0.001)
        #expect(!strip.showsShortcuts)
    }

    @Test("con muchas se ven las de alrededor de la activa y se cuentan las demás", arguments: [0, 25, 49])
    func manyTabsAreSummarized(active: Int) {
        let strip = TabStrip(count: 50, active: active, width: 1000)
        #expect(strip.visible.contains(active))
        #expect(strip.visible.count + strip.hidden == 50)
        #expect(strip.hidden > 0)
        #expect(strip.widths.allSatisfy { $0 >= TabStrip.tabWidth - 0.001 })
        #expect(strip.widths.reduce(0, +) + TabStrip.summaryWidth <= 1000.001)
    }

    @Test("en la ventana más estrecha queda al menos la activa")
    func narrowStripShowsTheActiveTab() {
        let strip = TabStrip(count: 50, active: 30, width: 150)
        #expect(strip.visible == 30..<31)
        #expect(strip.hidden == 49)
        #expect(TabStrip(count: 0, active: nil, width: 500).visible.isEmpty)
    }
}
