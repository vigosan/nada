# Modo lectura: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** ⌥⌘R muestra solo el artículo de la página en una columna cómoda y lo quita al pulsarlo otra vez o con esc.

**Architecture:** Readability 0.6.0 va embebida como cadena en `NadaCore/ReadabilityScript.swift`. `NadaCore/Reader.swift` genera el JavaScript que, sobre una copia del documento, extrae el artículo, lo limpia y lo pinta en una capa fija con shadow DOM encima de la página. La app lo ejecuta en el mundo `.defaultClient`, el mismo de las teclas vim, que buscan sus objetivos dentro de esa capa mientras está abierta.

**Tech Stack:** Swift 6, WebKit, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-01-reader-mode-design.md`

## Global Constraints

- Readability 0.6.0, sha256 `34dcab3d0832d0019f02990eed6b6124e029e8c32b9f0c6f2550544ff8dff174`, Apache 2.0. Licencia y versión en `ThirdParty/Readability/`.
- Tecla ⌥⌘R (`cmd+opt+r`), orden `reader_mode`, «Reader mode» / «Modo lectura», en el menú Ver.
- La capa: id `nada-reader`, `z-index: 2147483647`; las etiquetas de `f` se añaden después y quedan encima.
- Mínimo de texto para considerar artículo: 300 caracteres.
- Sin comentarios en el código. Un commit por task con título en inglés. `swift test` sin avisos.

## Review Focus

1. **Salir deja la página igual:** mismo scroll y mismo `overflow` del documento. `leavingRestoresThePage` (Task 2).
2. **HTML hostil en el artículo:** `script`, `iframe`, `on*`, `javascript:`. `articleIsSanitised` (Task 2).
3. **Una página que no es artículo:** no se pinta nada y se avisa. `nonArticleShowsNotice` (Task 2).
4. **`f` dentro del modo lectura:** etiqueta los enlaces del artículo, no los de la página tapada. `hintsTargetTheReader` (Task 3).
5. **esc con etiquetas a la vista:** quita las etiquetas, no sale del modo lectura. `escapeWithHintsKeepsReader` (Task 3).

---

### Task 1: Readability dentro de Nada

**Files:** Create `ThirdParty/Readability/LICENSE.md` (copia literal), `ThirdParty/Readability/README.md` (versión, origen, sha256), `Sources/NadaCore/ReadabilityScript.swift` (`enum ReadabilityScript { static let source = #""" … """# }` con el archivo literal). Test: `Tests/NadaCoreTests/ReaderTests.swift`.

- [ ] Test `readabilityParsesAnArticle`: en un WKWebView con un artículo de prueba (ocho párrafos), evaluar `ReadabilityScript.source + "; new Readability(document.cloneNode(true)).parse().title"` devuelve el título. Verlo fallar, embeber, verlo pasar. Commit `Vendor Mozilla's Readability 0.6.0`.

### Task 2: La capa de lectura

**Files:** Create `Sources/NadaCore/Reader.swift`, `Sources/NadaCore/Strings/ReaderStrings.swift`. Test: `ReaderTests.swift`.

**Produces:** `Reader.toggle(background: String, foreground: String, accent: String, fontFamily: String?, notice: String) -> String`, JavaScript que devuelve `"on"`, `"off"` o `"none"`. `Strings.readerMode` y `Strings.notAnArticle` («This page has no article to read» / «Esta página no tiene un artículo que leer»).

Tests (cada uno vista roja antes de implementar):
- `articleIsShownInAColumn`: devuelve `"on"`; existe `#nada-reader` con shadow root que contiene el título en un `h1` y los párrafos; la página no se ha tocado (`document.body.innerHTML` igual).
- `leavingRestoresThePage`: con la página desplazada 400 px y `overflow` en línea vacío, alternar dos veces devuelve `"on"` y `"off"`, no queda `#nada-reader`, `scrollY` sigue en 400 y `documentElement.style.overflow` vuelve a `""`. Lo mismo saliendo con un `keydown` de `Escape`.
- `articleIsSanitised`: un artículo con `<script>`, `<iframe>`, `<img onerror>`, `<a href="javascript:…">` y `<form>` no deja ninguno de ellos ni ningún atributo `on*` dentro del shadow root.
- `nonArticleShowsNotice`: una página con una línea de texto devuelve `"none"`, no crea `#nada-reader` y enseña el aviso con el texto recibido.
- `usesTheGivenLook`: los colores y la fuente recibidos aparecen en la hoja de estilo del shadow root; sin fuente, `system-ui`.

Commit `Show the article of a page in a reading column above it`.

### Task 3: Las teclas vim dentro de la capa

**Files:** Modify `Sources/NadaCore/VimKeys.swift` (los objetivos de las etiquetas salen de `document.getElementById("nada-reader")?.shadowRoot ?? document`). Test: `ReaderTests.swift`, con el script de teclas vim instalado.

- `hintsTargetTheReader`: con el modo lectura abierto, `f` etiqueta tantos enlaces como tiene el artículo, no los de la página.
- `vimScrollsTheReader`: `j` desplaza la capa (su `scrollTop` crece).
- `escapeWithHintsKeepsReader`: con etiquetas a la vista, esc las quita y la capa sigue.

Commit `Let vim keys and link hints work inside reader mode`.

### Task 4: La orden en Nada

**Files:** Modify `Sources/NadaCore/Palette.swift` (`PaletteAction.toggleReader`), `KeyBindings.swift` (orden y `("cmd+opt+r", "reader_mode")`), `MenuLayout.swift` (menú Ver), `Sources/Nada/BrowserController.swift` (ejecuta `Reader.toggle` con `Theme.colors` y `Theme.fontFamily` en `.defaultClient` sobre el panel con foco). Test: `KeyBindingsTests`.

- `readerModeHasAKeyAndACommand`: `cmd+opt+r` lleva a `.toggleReader`; la paleta encuentra «modo lectura» y «reader mode».
- Comprobar a mano en una instancia aislada: abrir un artículo real, ejecutar el JS de la orden con `nada eval` no vale (otro mundo), así que comprobar con `nada screenshot` tras lanzar la orden si es posible; si no, anotarlo como no comprobado.

Commit `Toggle reader mode with ⌥⌘R, from the palette and from the View menu`.
