extension Strings {
    public static let guide = Text(en: "Getting started", es: "Guía de inicio")
    public static let skipGuide = Text(en: "Skip the guide", es: "Saltar la guía")
    public static let escToSkip = Text(en: "esc to skip", es: "esc para saltar")
    public static let hintsShownLine = Text(en: "Type the letters of a link", es: "Escribe las letras de un enlace")

    public static func guideTitle(_ step: GuideStep) -> Text {
        switch step {
        case .palette: Text(en: "Open the palette", es: "Abre la paleta")
        case .split: Text(en: "Split the window in two", es: "Parte la ventana en dos")
        case .open: Text(en: "Type an address and press return", es: "Escribe una dirección y pulsa intro")
        case .hint: Text(en: "Press a link without the mouse", es: "Pulsa un enlace sin ratón")
        case .back: Text(en: "Come back to this pane", es: "Vuelve a este panel")
        case .close: Text(en: "Close this guide", es: "Cierra esta guía")
        }
    }

    public static func guideDetail(_ step: GuideStep) -> Text {
        switch step {
        case .palette:
            Text(
                en: "That box is all of Nada: addresses, searches, tabs and commands.",
                es: "Esa caja es todo Nada: direcciones, búsquedas, pestañas y órdenes."
            )
        case .split: Text(en: "Two pages at once, like in your terminal.", es: "Dos páginas a la vez, como en tu terminal.")
        case .open: Text(en: "For example, nada.vicent.io. A search works too.", es: "Por ejemplo, nada.vicent.io. También vale una búsqueda.")
        case .hint: Text(en: "Every link gets a label.", es: "Cada enlace recibe una etiqueta.")
        case .back: Text(en: "That is how you move between panes.", es: "Así te mueves entre paneles.")
        case .close: Text(en: "You know how to drive Nada. The rest is in the palette.", es: "Ya sabes manejar Nada. El resto está en la paleta.")
        }
    }

    public static func guideSummary(_ step: GuideStep) -> Text {
        switch step {
        case .palette: Text(en: "Open the palette", es: "Abrir la paleta")
        case .split: Text(en: "Split the window", es: "Partir la ventana")
        case .open: Text(en: "Open an address", es: "Abrir una dirección")
        case .hint: Text(en: "Press a link without the mouse", es: "Pulsar un enlace sin ratón")
        case .back: Text(en: "Move between panes", es: "Moverse entre paneles")
        case .close: Text(en: "Close this guide", es: "Cerrar esta guía")
        }
    }
}
