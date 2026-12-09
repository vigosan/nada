import CoreGraphics
import Testing
@testable import NadaCore

@Suite("Un atajo pasa la ventana por varios tamaños sin moverla del centro de la pantalla")
struct WindowSizeTests {
    private let screen = CGRect(x: 0, y: 25, width: 1200, height: 900)

    @Test("desde un tamaño cualquiera empieza por dos tercios, centrada, para que el primer toque sea predecible")
    func startsAtTwoThirdsCentered() {
        let next = WindowSize.next(after: CGRect(x: 10, y: 40, width: 500, height: 300), in: screen)
        #expect(next == CGRect(x: 200, y: 175, width: 800, height: 600))
    }

    @Test("cada toque pasa al siguiente tamaño y del más grande vuelve al primero")
    func cyclesThroughTheSizes() {
        let twoThirds = WindowSize.next(after: .zero, in: screen)
        let threeQuarters = WindowSize.next(after: twoThirds, in: screen)
        #expect(threeQuarters == CGRect(x: 150, y: 137.5, width: 900, height: 675))
        let full = WindowSize.next(after: threeQuarters, in: screen)
        #expect(full == screen)
        #expect(WindowSize.next(after: full, in: screen) == twoThirds)
    }

    @Test("si se ha movido la ventana sin cambiar su tamaño sigue la vuelta en vez de empezar de nuevo")
    func movedWindowKeepsItsPlaceInTheCycle() {
        let twoThirds = WindowSize.next(after: .zero, in: screen)
        let moved = twoThirds.offsetBy(dx: -150, dy: 60)
        #expect(WindowSize.next(after: moved, in: screen).width == 900)
    }
}
