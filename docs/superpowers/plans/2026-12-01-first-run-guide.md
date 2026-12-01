# Guía del primer arranque: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Que quien abre Nada por primera vez aprenda a manejarlo en un minuto pulsando las teclas de verdad.

**Architecture:** La lógica de pasos es una función pura en `NadaCore/Guide.swift`: recibe lo que hay en la ventana (`GuideFacts`) y dice qué paso toca. La guía se pinta en una página propia generada en Swift (`NadaCore/GuidePage.swift`), cargada en un panel marcado como guía. `BrowserController` reúne los hechos cada vez que algo cambia, pregunta el paso y se lo dice a la página con `evaluateJavaScript`. El script de teclas vim avisa cuando salen las etiquetas y cuando se pulsa un enlace con ellas.

**Tech Stack:** Swift 6 / Swift Package, AppKit, WebKit, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-01-first-run-guide-design.md`

## Global Constraints

- Seis pasos, en este orden: paleta (⌘K), partir (⌘D), abrir una dirección (↵), enlace sin ratón (`f`), volver a la guía (⌥⌘←), cerrar la guía (⌘W).
- Cada paso se cumple con la acción real. No hay botón «siguiente» y la guía no simula nada.
- Las teclas que se dibujan salen de `KeyBindings.label(for:)`, no son fijas.
- Textos en inglés y español con `Text(en:es:)` en `Sources/NadaCore/Strings/GuideStrings.swift`. Ningún parámetro `language` lleva valor por defecto.
- Colores de la página: los de `Theme` activo (fondo, texto y acento), pasados como parámetros.
- Con «Reducir movimiento», solo fundido (`@media (prefers-reduced-motion: reduce)`).
- La guía no aparece en ventanas privadas, no se guarda en la sesión ni entra en el historial.
- Preferencia `guide.shown` (Bool) en UserDefaults, por Mac. No se sincroniza.
- Dirección sugerida en el paso 3: `nada.vicent.io`.
- Sin dependencias nuevas. Sin comentarios en el código. Commits con un solo título en inglés, uno por task.
- `swift test` sin avisos ni fallos antes de cada commit.

## Review Focus

1. **Cerrar el panel de práctica a media guía.** La guía vuelve a «partir la ventana», no se queda pidiendo algo imposible. `closingThePracticePaneGoesBackToSplitting` (Task 1).
2. **Abrir una dirección con el foco en la guía** (alguien escribe y pulsa ↵ en el paso 1). La página cae al lado y la guía salta al paso de `f`. `openingFromTheGuideSkipsAhead` (Task 1) y comprobación a mano (Task 5).
3. **Atajos cambiados o quitados, y teclas vim desactivadas.** Los pasos sin tecla se omiten y la guía sigue teniendo final. `stepsWithoutAKeyAreLeftOut` (Task 2).
4. **Partir hacia abajo.** La tecla para volver apunta arriba. `theWayBackPointsAtTheGuide` (Task 2).
5. **Actualizar desde una versión anterior.** Quien ya tiene sesión o historial no ve la guía. `onlyANewPersonSeesTheGuide` (Task 2).

---

### Task 1: Qué paso toca

**Files:**
- Create: `Sources/NadaCore/Guide.swift`
- Test: `Tests/NadaCoreTests/GuideTests.swift`

**Interfaces:**
- Produces:

```swift
public enum GuideStep: Int, CaseIterable, Sendable { case palette, split, open, hint, back, close }

public struct GuideFacts: Equatable, Sendable {
    public var paletteOpen: Bool
    public var paneCount: Int
    public var practiceHasPage: Bool
    public var hintsShown: Bool
    public var hintUsed: Bool
    public var guideFocused: Bool
    public init(paletteOpen: Bool = false, paneCount: Int = 1, practiceHasPage: Bool = false,
                hintsShown: Bool = false, hintUsed: Bool = false, guideFocused: Bool = true)
}

public struct Guide: Equatable, Sendable {
    public init(steps: [GuideStep])
    public private(set) var step: GuideStep
    public private(set) var hintsShown: Bool
    public mutating func observe(_ facts: GuideFacts)
}
```

`steps` es la lista de pasos que se enseñan (Task 2 la calcula); `close` siempre está. `observe` recuerda lo ya hecho que no se ve en la ventana (paleta abierta alguna vez, enlace pulsado, vuelta a la guía) y deja en `step` el primer paso de `steps` sin cumplir:

| Paso | Cumplido cuando |
|---|---|
| `palette` | se vio `paletteOpen` alguna vez, o `paneCount > 1` |
| `split` | `paneCount > 1` |
| `open` | `paneCount > 1 && practiceHasPage` |
| `hint` | se vio `hintUsed` alguna vez |
| `back` | se vio `guideFocused` mientras el paso era `back` |
| `close` | nunca (la guía acaba cuando se cierra su panel) |

- [ ] **Step 1: Tests que fallan**

```swift
@Suite("La guía de inicio avanza con lo que la persona hace de verdad")
struct GuideTests {
    private let all = GuideStep.allCases

    @Test("recorre los seis pasos cuando se hacen en orden")
    func walksThroughEveryStepInOrder() {
        var guide = Guide(steps: all)
        #expect(guide.step == .palette)
        guide.observe(GuideFacts(paletteOpen: true))
        #expect(guide.step == .split)
        guide.observe(GuideFacts(paletteOpen: true, paneCount: 2, guideFocused: false))
        #expect(guide.step == .open)
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, guideFocused: false))
        #expect(guide.step == .hint)
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, hintsShown: true, guideFocused: false))
        #expect(guide.step == .hint && guide.hintsShown)
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, hintUsed: true, guideFocused: false))
        #expect(guide.step == .back)
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, guideFocused: true))
        #expect(guide.step == .close)
    }

    @Test("empezar con el foco en la guía no cuenta como haber vuelto a ella")
    func startingOnTheGuideIsNotComingBack() {
        var guide = Guide(steps: all)
        guide.observe(GuideFacts(guideFocused: true))
        #expect(guide.step == .palette)
    }

    @Test("abrir una dirección desde la guía la deja al lado y salta a pulsar un enlace")
    func openingFromTheGuideSkipsAhead() {
        var guide = Guide(steps: all)
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, guideFocused: false))
        #expect(guide.step == .hint)
    }

    @Test("si se cierra el panel de práctica vuelve a pedir partir la ventana, no algo imposible")
    func closingThePracticePaneGoesBackToSplitting() {
        var guide = Guide(steps: all)
        guide.observe(GuideFacts(paletteOpen: true, paneCount: 2, practiceHasPage: true, guideFocused: false))
        guide.observe(GuideFacts(paneCount: 1))
        #expect(guide.step == .split)
    }

    @Test("lo ya aprendido no se repite: tras pulsar un enlace y reabrir el panel, toca volver a la guía")
    func whatWasLearnedIsNotAskedAgain() {
        var guide = Guide(steps: all)
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, hintUsed: true, guideFocused: false))
        guide.observe(GuideFacts(paneCount: 1))
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, guideFocused: false))
        #expect(guide.step == .back)
    }

    @Test("sin el paso de los enlaces, de abrir una dirección se pasa a volver")
    func aMissingStepIsJumped() {
        var guide = Guide(steps: [.palette, .split, .open, .back, .close])
        guide.observe(GuideFacts(paneCount: 2, practiceHasPage: true, guideFocused: false))
        #expect(guide.step == .back)
    }
}
```

- [ ] **Step 2:** `swift test --filter GuideTests` → no compila (`Guide` no existe).
- [ ] **Step 3:** Implementar `Guide.swift` según la tabla.
- [ ] **Step 4:** `swift test` en verde.
- [ ] **Step 5:** Commit `Decide which step of the first run guide comes next from what is on the window`

---

### Task 2: Qué pasos y qué teclas, y cuándo aparece

**Files:**
- Modify: `Sources/NadaCore/Guide.swift`
- Test: `Tests/NadaCoreTests/GuideTests.swift`

**Interfaces:**
- Consumes: `GuideStep` (Task 1), `KeyBindings.label(for:)`, `Direction`, `SplitAxis`
- Produces:

```swift
public struct GuideKey: Equatable, Sendable { public let step: GuideStep; public let keys: String }

extension Guide {
    public static func keys(bindings: KeyBindings, vimKeys: Bool, split: SplitAxis) -> [GuideKey]
    public static func showsOnLaunch(shown: Bool, hasSession: Bool, hasHistory: Bool, isPrivate: Bool) -> Bool
}
```

`keys` devuelve, en orden, un `GuideKey` por paso que se enseña. La tecla de cada uno: `palette` → `label(for: .togglePalette)`; `split` → `label(for: .split(.horizontal))`; `open` → `"↵"`; `hint` → `"f"`, solo si `vimKeys`; `back` → `label(for: .focusPane(.left))` si `split == .horizontal`, `label(for: .focusPane(.up))` si `.vertical`; `close` → `label(for: .closeTab)`. Un paso con etiqueta vacía se omite, salvo `close`, que siempre está (con `keys` vacío si no hay atajo). Si se omite `split`, se omiten también `open`, `hint` y `back`.

- [ ] **Step 1: Tests que fallan**

```swift
@Test("con los atajos de fábrica enseña las seis teclas")
func factoryShortcutsTeachSixKeys() {
    let keys = Guide.keys(bindings: KeyBindings(config: ""), vimKeys: true, split: .horizontal)
    #expect(keys.map(\.step) == GuideStep.allCases)
    #expect(keys.map(\.keys) == ["⌘K", "⌘D", "↵", "f", "⌥⌘←", "⌘W"])
}

@Test("la tecla para volver apunta hacia donde quedó la guía")
func theWayBackPointsAtTheGuide() {
    let keys = Guide.keys(bindings: KeyBindings(config: ""), vimKeys: true, split: .vertical)
    #expect(keys.first { $0.step == .back }?.keys == "⌥⌘↑")
}

@Test("un paso sin tecla no se enseña, y la guía sigue teniendo final")
func stepsWithoutAKeyAreLeftOut() {
    let rebound = KeyBindings(config: "keybind = ctrl+p=palette\nkeybind = opt+cmd+left=unbind")
    let keys = Guide.keys(bindings: rebound, vimKeys: false, split: .horizontal)
    #expect(keys.map(\.step) == [.palette, .split, .open, .close])
    #expect(keys.first?.keys == "⌃P")
    let noSplit = Guide.keys(bindings: KeyBindings(config: "keybind = cmd+d=unbind"), vimKeys: true, split: .horizontal)
    #expect(noSplit.map(\.step) == [.palette, .close])
}

@Test("solo la ve quien llega de nuevo: ni quien actualiza, ni una ventana privada, ni dos veces")
func onlyANewPersonSeesTheGuide() {
    #expect(Guide.showsOnLaunch(shown: false, hasSession: false, hasHistory: false, isPrivate: false))
    #expect(!Guide.showsOnLaunch(shown: true, hasSession: false, hasHistory: false, isPrivate: false))
    #expect(!Guide.showsOnLaunch(shown: false, hasSession: true, hasHistory: false, isPrivate: false))
    #expect(!Guide.showsOnLaunch(shown: false, hasSession: false, hasHistory: true, isPrivate: false))
    #expect(!Guide.showsOnLaunch(shown: false, hasSession: false, hasHistory: false, isPrivate: true))
}
```

Antes de escribir, comprobar con un test rápido qué devuelve hoy `KeyBindings(config: "").label(for: .focusPane(.left))` y ajustar las cadenas esperadas al formato real de `KeyCombo.label` (el orden de los símbolos lo decide ese código, no este plan).

- [ ] **Step 2:** `swift test --filter GuideTests` → falla.
- [ ] **Step 3:** Implementar.
- [ ] **Step 4:** `swift test` en verde.
- [ ] **Step 5:** Commit `Choose the keys the first run guide teaches from the current shortcuts`

---

### Task 3: La página de la guía

**Files:**
- Create: `Sources/NadaCore/GuidePage.swift`, `Sources/NadaCore/Strings/GuideStrings.swift`
- Test: `Tests/NadaCoreTests/GuidePageTests.swift`

**Interfaces:**
- Consumes: `GuideKey`, `GuideStep`, `Language`, `Text`
- Produces:

```swift
public enum GuidePage {
    public static let message = "nadaGuide"
    public static func html(keys: [GuideKey], language: Language, background: String, foreground: String, accent: String) -> String
    public static func show(_ step: GuideStep, hintsShown: Bool, guideFocused: Bool) -> String
}
```

- `html`: documento completo con `<html lang>`, `<title>` = «Guía de inicio» / «Getting started», y los colores recibidos como variables CSS. Un `<section data-step="palette">` por paso de `keys`, con las teclas dibujadas (un `<kbd>` por carácter de `keys`), una frase y una línea de apoyo; ocultos todos menos el actual. Puntos de progreso, uno por paso. El último paso (`close`) es la lista completa: una fila por paso con su frase corta y sus teclas, marcadas con ✓ las anteriores.
- El pie tiene dos textos: «esc para saltar» / «esc to skip» y «⌘K › Saltar la guía» / «⌘K › Skip the guide» (con la tecla real de la paleta); la página enseña uno u otro según `guideFocused`.
- El paso `hint` tiene dos frases, una para antes de que salgan las etiquetas y otra con ellas a la vista.
- La página define `window.nadaGuide.show(step, hintsShown, guideFocused)`: hunde las teclas del paso que se deja y enseña el nuevo. Pulsar esc con el foco en la página envía `"skip"` a `webkit.messageHandlers.nadaGuide`.
- `show(...)` devuelve el JavaScript que llama a esa función, con el nombre del paso como cadena.
- Textos de cada paso (frase / apoyo), en los dos idiomas:
  - `palette`: «Abre la paleta» / «Esa caja es todo Nada: direcciones, búsquedas, pestañas y órdenes.» — «Open the palette» / «That box is all of Nada: addresses, searches, tabs and commands.»
  - `split`: «Parte la ventana en dos» / «Dos páginas a la vez, como en tu terminal.» — «Split the window in two» / «Two pages at once, like in your terminal.»
  - `open`: «Escribe una dirección y pulsa intro» / «Por ejemplo, nada.vicent.io. También vale una búsqueda.» — «Type an address and press return» / «For example, nada.vicent.io. A search works too.»
  - `hint`: «Pulsa un enlace sin ratón» / «Cada enlace recibe una etiqueta.» y, con etiquetas, «Escribe las letras de un enlace» — «Press a link without the mouse» / «Every link gets a label.» / «Type the letters of a link»
  - `back`: «Vuelve a este panel» / «Así te mueves entre paneles.» — «Come back to this pane» / «That is how you move between panes.»
  - `close`: «Cierra esta guía» / «Ya sabes manejar Nada. El resto está en la paleta.» — «Close this guide» / «You know how to drive Nada. The rest is in the palette.»

- [ ] **Step 1: Tests que fallan**

```swift
@Suite("La página de la guía enseña una tecla cada vez, en el idioma de la persona")
struct GuidePageTests {
    private let keys = Guide.keys(bindings: KeyBindings(config: ""), vimKeys: true, split: .horizontal)

    private func page(_ language: Language) -> String {
        GuidePage.html(keys: keys, language: language, background: "#1b1c27", foreground: "#cdd0e6", accent: "#6cc4f2")
    }

    @Test("dibuja cada tecla por separado para que se lea como teclado, no como texto")
    func drawsEachKeyOnItsOwn() {
        #expect(page(.es).contains("<kbd>⌘</kbd><kbd>K</kbd>"))
        #expect(page(.es).contains("data-step=\"split\""))
    }

    @Test("habla español o inglés y lo declara, para que el lector de pantalla lo lea bien")
    func speaksTheLanguageOfThePerson() {
        #expect(page(.es).contains("lang=\"es\"") && page(.es).contains("Parte la ventana en dos"))
        #expect(page(.en).contains("lang=\"en\"") && page(.en).contains("Split the window in two"))
        #expect(page(.en).contains("<title>Getting started</title>"))
    }

    @Test("usa los colores del tema activo, no unos fijos")
    func usesTheThemeColours() {
        let html = GuidePage.html(keys: keys, language: .es, background: "#ffffff", foreground: "#111111", accent: "#ff0000")
        #expect(html.contains("#ffffff") && html.contains("#111111") && html.contains("#ff0000"))
        #expect(!html.contains("#1b1c27"))
    }

    @Test("no enseña un paso que se ha omitido")
    func leavesOutMissingSteps() {
        let short = Guide.keys(bindings: KeyBindings(config: ""), vimKeys: false, split: .horizontal)
        let html = GuidePage.html(keys: short, language: .es, background: "#000000", foreground: "#ffffff", accent: "#ff0000")
        #expect(!html.contains("data-step=\"hint\""))
    }

    @Test("respeta «reducir movimiento» y avisa a Nada cuando se pulsa esc")
    func respectsReducedMotionAndReportsEscape() {
        #expect(page(.es).contains("prefers-reduced-motion: reduce"))
        #expect(page(.es).contains("messageHandlers.nadaGuide"))
    }

    @Test("la orden para cambiar de paso nombra el paso y lo que la página no puede saber sola")
    func theShowCommandNamesTheStep() {
        #expect(GuidePage.show(.hint, hintsShown: true, guideFocused: false) == "window.nadaGuide.show(\"hint\", true, false)")
    }
}
```

- [ ] **Step 2:** `swift test --filter GuidePageTests` → no compila.
- [ ] **Step 3:** Implementar. Aspecto según la maqueta A y el cierre C de `.superpowers/brainstorm/80783-1796148190/content/guia-estilos.html`: una cosa centrada, teclas grandes con borde inferior más grueso, texto del sistema. Sin rebote en las transiciones.
- [ ] **Step 4:** `swift test` en verde.
- [ ] **Step 5:** Commit `Draw the first run guide as a page with one key at a time`

---

### Task 4: Las etiquetas de `f` avisan

**Files:**
- Modify: `Sources/NadaCore/VimKeys.swift`
- Modify: `Sources/Nada/VimKeysModule.swift`
- Test: `Tests/NadaCoreTests/VimKeysTests.swift`

**Interfaces:**
- Produces:
  - `VimKeys.hintsMessage = "nadaHints"`: el script envía `"shown"` al enseñar las etiquetas, `"hidden"` al quitarlas sin elegir y `"used"` al pulsar un elemento con su etiqueta.
  - `VimKeys.hideHints: String`: JavaScript que quita las etiquetas a la vista, para ejecutar en el mundo `.defaultClient`.
  - `VimKeysModule.init(openInPane:onHints:)` con `onHints: @escaping (String, WKWebView) -> Void`.

- [ ] **Step 1: Tests que fallan.** En `VimKeysTests`, con el mismo arnés `page(_:)` que ya usan (registrando además un manejador para `VimKeys.hintsMessage` que guarde lo recibido):

```swift
@Test("avisa cuando salen las etiquetas, cuando se pulsa un enlace con ellas y cuando se cierran sin elegir")
func hintsReportWhatHappens() async throws
```

Debe pulsar `f` sobre una página con un enlace y esperar `["shown"]`; escribir la etiqueta y esperar `["shown", "used"]`; y en otra página pulsar `f` dos veces y esperar `["shown", "hidden"]`.

```swift
@Test("la guía puede quitar las etiquetas desde fuera sin dejar el teclado atrapado")
func hintsCanBeHiddenFromOutside() async throws
```

Debe enseñar las etiquetas, ejecutar `VimKeys.hideHints`, comprobar que `#nada-hints` ya no existe y que una `j` posterior vuelve a desplazar la página.

- [ ] **Step 2:** `swift test --filter VimKeysTests` → fallan.
- [ ] **Step 3:** Implementar en el script y pasar los avisos por `VimKeysModule`.
- [ ] **Step 4:** `swift test` en verde.
- [ ] **Step 5:** Commit `Report when link hints appear, are used or are dismissed`

---

### Task 5: La guía dentro de Nada

**Files:**
- Create: `Sources/Nada/BrowserController+Guide.swift`
- Modify: `Sources/Nada/BrowserController.swift`, `Sources/Nada/Tab.swift` (`Pane.isGuide`), `Sources/Nada/AppDelegate.swift` (crear `VimKeysModule` con `onHints`), `Sources/NadaCore/Palette.swift` (`PaletteAction.openGuide`), `Sources/NadaCore/KeyBindings.swift` (orden nueva), `Sources/NadaCore/MenuLayout.swift` (menú Ayuda)
- Test: `Tests/NadaCoreTests/KeyBindingsTests.swift`, `MenuLayoutTests.swift`

**Interfaces:**
- Consumes: todo lo anterior.
- Produces: `Command(name: "guide", group: .window, title: Text(en: "Getting started", es: "Guía de inicio"), action: .openGuide)`, colocada en el menú Ayuda encima de `support`.

Comportamiento, todo según el spec:

1. **Abrir.** `.openGuide` abre una pestaña nueva con un panel `isGuide`, carga `GuidePage.html` con los colores de `Theme` y crea `Guide(steps:)` con `Guide.keys(...)`. Solo una guía por ventana: si ya hay una, la activa.
2. **Primer arranque.** En `restoreSession`, cuando no hay sesión que restaurar y `Guide.showsOnLaunch(...)` dice que sí, se abre la guía en lugar de la pestaña vacía con la paleta, y se guarda `guide.shown = true` en ese momento.
3. **Seguir el paso.** Una función `updateGuide()` reúne `GuideFacts` de la ventana real, llama a `observe` y, si cambia el paso, `hintsShown` o el foco, ejecuta `GuidePage.show(...)` en la página. Se llama desde `refresh()`, desde `openPalette` y `closePalette`, y al recibir avisos de etiquetas. `practiceHasPage` es cierto cuando algún panel de la pestaña que no es la guía no está en blanco o está cargando.
4. **La guía no se sustituye.** En `open(_:)`, si el panel con foco es la guía, la dirección se abre con `openInPane(_:from:)`.
5. **Paso de `f`.** Al entrar en `hint`, ejecutar `document.activeElement?.blur()` en el panel de práctica y darle el foco.
6. **Saltar y terminar.** Tres caminos que acaban en la misma función `endGuide()`: el mensaje `"skip"` de la página, la orden `ModuleCommand(id: "guide.skip", title: «Saltar la guía» / «Skip the guide»)` que se añade a las órdenes de la paleta solo mientras hay guía (y se atiende en `.module` antes de preguntar a los módulos), y cerrar su panel. `endGuide()` cierra el panel de la guía si sigue abierto, ejecuta `VimKeys.hideHints` en los demás paneles de esa pestaña y olvida la guía. Si era lo único abierto, queda una pestaña en blanco con la paleta.
7. **No deja rastro.** `saveState()` llama a `endGuide()` antes de guardar. El panel de la guía no cuenta como «en blanco» para `open(_:)`.

- [ ] **Step 1: Tests que fallan**

```swift
@Test("la guía se puede repetir desde la paleta y desde el menú Ayuda, que es donde alguien la buscaría")
func theGuideCanBeOpenedAgain() throws {
    #expect(Palette.items(query: "guía", tabTitles: [], language: .es).first?.action == .openGuide)
    #expect(Palette.items(query: "getting started", tabTitles: [], language: .en).first?.action == .openGuide)
    let help = try #require(MenuLayout.menus.first { $0.title == Strings.helpMenu })
    #expect(commands(in: help.entries).contains("guide"))
}
```

(En `MenuLayoutTests`, que ya tiene el ayudante `commands(in:)`.)

- [ ] **Step 2:** `swift test` → no compila (`.openGuide` no existe).
- [ ] **Step 3:** Añadir la orden y la acción; `swift test` en verde.
- [ ] **Step 4:** Implementar los siete puntos de comportamiento.
- [ ] **Step 5:** `swift test` en verde y `swift build -c release` sin avisos nuevos.
- [ ] **Step 6: Comprobar a mano** en una instancia aislada (carpeta de usuario propia con `CFFIXED_USER_HOME`, `NADA_SOCKET` y `NADA_SYNC_FOLDER` propios, `remote-control = true` en su config), en español y en inglés:
  - arranque limpio → aparece la guía en el paso de la paleta (`nada text` lo lee);
  - `nada open https://example.com` con el foco en la guía → la página cae al lado y la guía pasa al paso de `f`;
  - segundo arranque de la misma carpeta → no hay guía;
  - una carpeta con `session.json` o historial previos → no hay guía.

  Las pulsaciones reales (⌘K, ⌘D, `f`, ⌥⌘←, ⌘W, esc) hay que probarlas con el teclado. Si no se pueden enviar desde fuera, anotarlo en el informe como no comprobado.
- [ ] **Step 7:** Commit `Teach Nada on first launch with a guide that follows the real keys`

---

### Task 6: Repaso final

- [ ] **Step 1:** `make test` en verde.
- [ ] **Step 2:** Añadir la guía a la web (`web/content.ts`, sección de lo que hace Nada, en inglés y español) solo si Vicent lo pide; no forma parte de este plan.
- [ ] **Step 3:** Anotar en el informe final qué se vio funcionando y qué no se pudo comprobar a mano.
