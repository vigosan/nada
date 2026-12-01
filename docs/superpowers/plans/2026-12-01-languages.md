# Nada en inglés y en español: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Que todo lo que se lee en Nada salga en inglés o en español según el idioma del sistema.

**Architecture:** Un tipo `Text` en `NadaCore` guarda cada texto en sus dos idiomas y un `Language` dice cuál toca. La app decide el idioma una vez al arrancar (`appLanguage`) y lo pasa como parámetro a la lógica de `NadaCore`, que nunca lo lee de un estado global. Los textos viven todos en `NadaCore`, en un `enum Strings` repartido por zonas.

**Tech Stack:** Swift 6 / Swift Package, AppKit, WebKit, Swift Testing.

**Spec:** `docs/superpowers/specs/2026-12-01-languages-design.md`

## Global Constraints

- Idiomas: inglés (`en`) y español (`es`). Si ninguno está entre los preferidos de la persona, inglés.
- Los textos en español de hoy no cambian ni una letra. Cada texto pasa tal cual al campo `es`.
- Inglés con el vocabulario de `web/content.ts`. Ya fijados ahí: «New tab», «Close pane or tab», «Split right», «Split down», «Open», «Search», «URL, search, tab or command…». Glosario para el resto: pestaña = tab, panel = pane, paleta = palette, orden = command, marcadores = bookmarks, atajos de teclado = keyboard shortcuts, ajustes = settings, divisor = divider, descargas = downloads. Mayúscula solo en la primera palabra.
- Comillas: «angulares» en español, "rectas" en inglés.
- No se traducen: los nombres de órdenes y claves del config, los `NSLog`, los errores de config y de atajos (solo van a `NSLog`, `AppDelegate.swift:94`), el nombre de archivo de reserva `descarga` de `Downloads.freeName`, ni el valor guardado `Bookmarks.uncategorized`.
- Ningún parámetro `language` lleva valor por defecto: olvidarlo no debe compilar.
- Sin dependencias nuevas ni recursos, salvo los dos `InfoPlist.strings` de la Task 9.
- Es un cambio de textos: ninguna orden, atajo ni pantalla cambia de comportamiento.
- Sin comentarios en el código. Commits con un solo título en inglés, sin cuerpo ni prefijos, uno por task.
- `swift test` sin avisos ni fallos antes de cada commit.

## Review Focus

1. **Un Mac con el config sin tocar, escrito en español por una versión anterior, que ahora arranca en inglés.** La sincronización debe seguir viéndolo como «de fábrica» y no dejar que pise el config real de otro Mac. Lo cubre `untouchedTemplateInTheOtherLanguageStillLosesToARealConfig` (Task 5).
2. **Listas de idiomas que no son solo «es» o «en»:** `["ca-ES", "es-ES", "en-US"]`, `["es-419"]`, `["en-GB", "es-ES"]`, `["fr-FR"]`, lista vacía. Lo cubre `languageFollowsTheFirstSupportedPreference` (Task 1).
3. **Quien ya tiene marcadores en «Sin categoría» y usa Nada en inglés.** Debe ver «Uncategorized» y, al guardar ahí, no crear una categoría nueva. Lo cubre `uncategorizedIsTranslatedOnlyOnScreen` (Task 3).
4. **Buscar una orden en la paleta en inglés.** Escribir «split» debe encontrar «Split right». Lo cubre `commandsAreFoundByTheirEnglishName` (Task 2).
5. **Los menús Ventana y Ayuda en inglés.** macOS les añade sus propias entradas solo si la app se los señala; hoy se reconocen comparando el título con «Ventana» y «Ayuda». Lo cubre `windowAndHelpMenusAreRecognisedInEveryLanguage` (Task 4).

---

### Task 1: Idioma y texto en dos idiomas

**Files:**
- Create: `Sources/NadaCore/Language.swift`
- Create: `Sources/Nada/AppLanguage.swift`
- Test: `Tests/NadaCoreTests/LanguageTests.swift`

**Interfaces:**
- Produces:
  - `public enum Language: String, CaseIterable, Sendable { case en, es }`
  - `public static func matching(_ preferred: [String]) -> Language` en `Language`
  - `public struct Text: Equatable, Sendable` con `public init(en: String, es: String)`, `public init(_ same: String)` y `public subscript(_ language: Language) -> String`
  - `public enum Strings {}` vacío, que las demás tasks amplían con `extension Strings` en `Sources/NadaCore/Strings/<Zona>.swift`
  - En la app: `let appLanguage = Language.matching(Locale.preferredLanguages)`

- [ ] **Step 1: Test que falla**

```swift
@Suite("Nada habla el idioma que macOS elegiría para una app en inglés y español")
struct LanguageTests {
    @Test("gana el primer idioma de la lista de la persona que Nada tenga, como hace macOS con sus propios diálogos",
          arguments: [
            (["es-ES"], Language.es), (["es-419"], .es), (["ca-ES", "es-ES", "en-US"], .es),
            (["en-GB", "es-ES"], .en), (["fr-FR"], .en), ([], .en), (["ES"], .es),
          ])
    func languageFollowsTheFirstSupportedPreference(preferred: [String], expected: Language) {
        #expect(Language.matching(preferred) == expected)
    }

    @Test("un texto da su versión en cada idioma, y un nombre propio es el mismo en los dos")
    func textAnswersInEachLanguage() {
        let text = Text(en: "New tab", es: "Pestaña nueva")
        #expect(text[.en] == "New tab")
        #expect(text[.es] == "Pestaña nueva")
        #expect(Text("Nada")[.en] == Text("Nada")[.es])
    }
}
```

- [ ] **Step 2:** `swift test --filter LanguageTests` → falla porque `Language` no existe.
- [ ] **Step 3:** Implementar en `Language.swift`. `matching` mira solo el código de idioma antes del primer `-` o `_`, sin distinguir mayúsculas.
- [ ] **Step 4:** Crear `AppLanguage.swift` con la constante `appLanguage`.
- [ ] **Step 5:** `swift test` → todo en verde. `swift build` sin avisos.
- [ ] **Step 6:** Commit `Choose between English and Spanish from the person's preferred languages`

---

### Task 2: Órdenes y grupos en los dos idiomas

Es la task que abre el camino del idioma por el código: `Command.title` deja de ser `String`, así que todo lo que lo lee recibe un `language`.

**Files:**
- Create: `Sources/NadaCore/Strings/Commands.swift`
- Modify: `Sources/NadaCore/KeyBindings.swift` (`CommandGroup.title`, `Command`)
- Modify: `Sources/NadaCore/Palette.swift` (`items`, `settingsItems`, `commands`)
- Modify: `Sources/NadaCore/Config.swift` (`template`)
- Modify: `Sources/Nada/AppDelegate.swift`, `Sources/Nada/BrowserController.swift`, `Sources/Nada/SyncModule.swift` (pasan `appLanguage`)
- Test: `Tests/NadaCoreTests/KeyBindingsTests.swift`, `PaletteTests.swift`, `ConfigTests.swift`, `SyncTests.swift`

**Interfaces:**
- Consumes: `Language`, `Text`, `Strings`, `appLanguage` (Task 1)
- Produces:
  - `Command.title: Text` y `CommandGroup.title: Text`
  - `Palette.items(query:tabTitles:activeTab:moduleCommands:searchEngine:bindings:history:bookmarks:language:)` con `language: Language` al final y sin valor por defecto
  - `Palette.settingsItems(...)` con el mismo `language:` al final
  - `Config.template(_ language: Language) -> String` sustituye a la propiedad `Config.template`. En esta task solo cambian de idioma los títulos de las órdenes; los comentarios de cabecera siguen en español hasta la Task 5.

- [ ] **Step 1: Tests que fallan.** En los tests existentes, añadir `language: .es` a cada llamada a `Palette.items` y `Palette.settingsItems`, y cambiar `Config.template` por `Config.template(.es)`. Añadir en `PaletteTests`:

```swift
@Test("en inglés las órdenes se encuentran por su nombre en inglés, que es el que la persona ve")
func commandsAreFoundByTheirEnglishName() {
    let items = Palette.items(query: "split", tabTitles: [], language: .en)
    #expect(items.map(\.title).contains("Split right"))
    #expect(items.map(\.action).contains(.split(.horizontal)))
}
```

Y en `KeyBindingsTests`:

```swift
@Test("ninguna orden se queda sin nombre en un idioma: aparecería como una fila vacía en la paleta")
func everyCommandIsNamedInBothLanguages() {
    for command in Command.all {
        #expect(!command.title[.en].isEmpty && !command.title[.es].isEmpty, "\(command.name)")
    }
    #expect(Command.all.first { $0.name == "new_tab" }?.title == Text(en: "New tab", es: "Pestaña nueva"))
    #expect(Command.all.first { $0.name == "close" }?.title[.en] == "Close pane or tab")
}
```

- [ ] **Step 2:** `swift test` → no compila (`language:` no existe).
- [ ] **Step 3:** Mover los títulos de `Command.all` y `CommandGroup` a `Strings` (en `Strings/Commands.swift`) con su inglés, y cambiar los tipos. «Pestaña N» → `Text(en: "Tab N", es: "Pestaña N")`.
- [ ] **Step 4:** Añadir `language` a `Palette` y `Config.template`, y pasar `appLanguage` desde la app (menús, paleta, ajustes, `editKeyBindings`, `SyncModule`).
- [ ] **Step 5:** `swift test` en verde, `swift build` sin avisos.
- [ ] **Step 6:** Commit `Name every command in English and Spanish`

---

### Task 3: Textos de la paleta

**Files:**
- Create: `Sources/NadaCore/Strings/Palette.swift`
- Modify: `Sources/NadaCore/Palette.swift` (todos los literales: `SettingsSection.path`, abrir, buscar, coincidencias, marcadores, descargas, «Ir a pestaña»)
- Modify: `Sources/NadaCore/Bookmarks.swift`
- Modify: `Sources/Nada/BrowserController.swift:590-600` (textos de ayuda de la caja), `Sources/Nada/Tab.swift:61`
- Test: `Tests/NadaCoreTests/PaletteTests.swift`, `BookmarksTests.swift`

**Interfaces:**
- Consumes: Task 1 y 2
- Produces:
  - `SettingsSection.path(_ language: Language) -> String`
  - `language: Language` al final de `Palette.findItems`, `bookmarkSaveItems`, `bookmarkItems`, `bookmarkRenameItems` y `downloadItems`
  - `Bookmarks.displayName(of category: String, _ language: Language) -> String`: devuelve «Uncategorized» / «Sin categoría» cuando `category == Bookmarks.uncategorized`, y `category` sin tocar en cualquier otro caso

- [ ] **Step 1: Tests que fallan.** Añadir `language: .es` a las llamadas existentes. Nuevos:

```swift
@Test("«Sin categoría» se guarda siempre igual y solo se traduce en pantalla: si no, en inglés nacería una segunda categoría")
func uncategorizedIsTranslatedOnlyOnScreen() {
    let page = URL(string: "https://example.com")!
    let items = Palette.bookmarkSaveItems(query: "", bookmarks: Bookmarks(), page: page, language: .en)
    #expect(items.first?.title == "Uncategorized")
    #expect(items.first?.action == .saveBookmark(category: "Sin categoría"))
    #expect(Bookmarks.displayName(of: "Recetas", .en) == "Recetas")
}

@Test("en inglés la paleta ofrece abrir y buscar con comillas rectas")
func openAndSearchAreOfferedInEnglish() {
    let items = Palette.items(query: "swift testing", tabTitles: [], language: .en)
    #expect(items.last?.title == "Search \"swift testing\"")
    #expect(Palette.items(query: "", tabTitles: ["Docs"], language: .en).first?.title == "Go to tab: Docs")
}
```

- [ ] **Step 2:** `swift test` → no compila.
- [ ] **Step 3:** Pasar cada literal a `Strings` y usar `Bookmarks.displayName` en todo sitio donde una categoría se pinta (filas, `★ categoría`, «Marcadores › categoría», «Renombrar «…»»). Las acciones siguen llevando el valor guardado.
- [ ] **Step 4:** `swift test` en verde.
- [ ] **Step 5:** Commit `Show the palette in English and Spanish`

---

### Task 4: Barra de menús

**Files:**
- Create: `Sources/NadaCore/Strings/Menus.swift`
- Modify: `Sources/NadaCore/MenuLayout.swift` (`MenuSection.title: Text`, `.submenu(Text, …)`)
- Modify: `Sources/Nada/AppDelegate.swift:30-45` (`systemItems`) y `:166-200`
- Test: `Tests/NadaCoreTests/MenuLayoutTests.swift`

**Interfaces:**
- Consumes: Task 1 y 2
- Produces: `Strings.windowMenu: Text` («Window» / «Ventana») y `Strings.helpMenu: Text` («Help» / «Ayuda»), con los que `AppDelegate` reconoce esos dos menús comparando `Text`, no cadenas.

- [ ] **Step 1: Test que falla**

```swift
@Test("Ventana y Ayuda se reconocen en cualquier idioma, porque macOS solo les añade sus entradas si Nada se los señala")
func windowAndHelpMenusAreRecognisedInEveryLanguage() {
    #expect(MenuLayout.menus.filter { $0.title == Strings.windowMenu }.count == 1)
    #expect(MenuLayout.menus.filter { $0.title == Strings.helpMenu }.count == 1)
    #expect(Strings.windowMenu[.en] == "Window")
    #expect(Strings.helpMenu[.en] == "Help")
}
```

Adaptar los tests existentes que comparan títulos en español a `title[.es]`.

- [ ] **Step 2:** `swift test --filter MenuLayoutTests` → falla.
- [ ] **Step 3:** Convertir títulos de menús y submenús, y los de `systemItems` (inglés con los nombres estándar de macOS: «About Nada», «Hide Nada», «Hide Others», «Show All», «Quit Nada», «Undo», «Redo», «Cut», «Copy», «Paste», «Select All», «Check for Updates…»).
- [ ] **Step 4:** `swift test` en verde.
- [ ] **Step 5:** Commit `Show the menu bar in English and Spanish`

---

### Task 5: Plantilla del config y sincronización

**Files:**
- Create: `Sources/NadaCore/Strings/Config.swift`
- Modify: `Sources/NadaCore/Config.swift` (comentarios de la plantilla)
- Modify: `Sources/NadaCore/Sync.swift:100`
- Test: `Tests/NadaCoreTests/ConfigTests.swift`, `SyncTests.swift`

**Interfaces:**
- Consumes: `Config.template(_:)` (Task 2)
- Produces: `Config.isTemplate(_ text: String) -> Bool`, cierto si `text` es la plantilla en cualquiera de los idiomas.

- [ ] **Step 1: Tests que fallan.** En `ConfigTests`:

```swift
@Test("la plantilla se explica en el idioma de la persona y sigue siendo un config válido en los dos")
func templateIsExplainedInBothLanguages() {
    #expect(Config.template(.en).contains("# Nada configuration, with Ghostty's syntax."))
    #expect(Config.template(.es).contains("# Configuración de Nada, con la sintaxis de Ghostty."))
    for language in Language.allCases {
        #expect(Config(text: Config.template(language)).errors.isEmpty)
        #expect(Config.isTemplate(Config.template(language)))
    }
    #expect(!Config.isTemplate("theme = nada"))
}
```

En `SyncTests`, junto al test que hoy cubre que un Mac nuevo con el config de fábrica no pisa a los demás, uno igual pero con el config propio en `Config.template(.es)` y los valores de fábrica en `Config.template(.en)`:

```swift
@Test("un config sin tocar escrito en el otro idioma sigue siendo de fábrica: no puede pisar el config real de otro Mac")
func untouchedTemplateInTheOtherLanguageStillLosesToARealConfig()
```

Debe comprobar que el config sellado del Mac que se une lleva fecha `Sync.epoch`.

- [ ] **Step 2:** `swift test` → fallan.
- [ ] **Step 3:** Traducir los comentarios de la plantilla, implementar `isTemplate` y usarlo en `Sync.swift:100` en lugar de `current.config == defaults.config`.
- [ ] **Step 4:** `swift test` en verde.
- [ ] **Step 5:** Commit `Write the config template in the person's language and keep it a factory default for sync`

---

### Task 6: Ajustes y estado de la sincronización

**Files:**
- Create: `Sources/NadaCore/Strings/Settings.swift`
- Modify: `Sources/NadaCore/Sync.swift:268-292` (`SyncStatus.label`, `ago`)
- Modify: `Sources/Nada/BrowserController.swift:65-66`, `VimKeysModule.swift:19`, `AdBlockModule.swift:26`, `SyncModule.swift` (título del ajuste y todos los `fail("…")` / `.failed("…")`)
- Test: `Tests/NadaCoreTests/SyncTests.swift`

**Interfaces:**
- Consumes: Task 1
- Produces: `SyncStatus.label(now: Date, _ language: Language) -> String`

- [ ] **Step 1: Test que falla.** Adaptar los existentes a `label(now:, .es)` y añadir:

```swift
@Test("el estado de la sincronización se lee en inglés: es lo único que dice si está funcionando")
func syncStatusReadsInEnglish() {
    let now = Date()
    #expect(SyncStatus.off.label(now: now, .en) == "Off")
    #expect(SyncStatus.waiting.label(now: now, .en) == "iCloud · waiting")
    #expect(SyncStatus.synced(now.addingTimeInterval(-10)).label(now: now, .en) == "iCloud · now")
    #expect(SyncStatus.synced(now.addingTimeInterval(-300)).label(now: now, .en) == "iCloud · 5 min ago")
    #expect(SyncStatus.synced(now.addingTimeInterval(-7200)).label(now: now, .en) == "iCloud · 2 h ago")
}
```

- [ ] **Step 2:** `swift test --filter SyncTests` → falla.
- [ ] **Step 3:** Convertir. Valores de ajustes en inglés: «On» / «Off». Los mensajes de fallo de `SyncModule` se guardan ya en el idioma de la app (`SyncStatus.failed` sigue llevando un `String`).
- [ ] **Step 4:** `swift test` en verde.
- [ ] **Step 5:** Commit `Show the settings and the sync status in English and Spanish`

---

### Task 7: Diálogos, avisos y página de error

**Files:**
- Create: `Sources/NadaCore/Strings/Dialogs.swift`
- Modify: `Sources/NadaCore/Pages.swift` (`ErrorPage`)
- Modify: `Sources/Nada/BrowserController+Pages.swift`, `BrowserController.swift:532-552`, `BrowserController+Downloads.swift`, `ExtensionsModule.swift`
- Test: `Tests/NadaCoreTests/PagesTests.swift`

**Interfaces:**
- Consumes: Task 1
- Produces: `ErrorPage.html(url: URL, reason: String, language: Language) -> String`. La página lleva `<html lang="…">` con el código del idioma.

- [ ] **Step 1: Test que falla.** Adaptar los existentes a `language: .es` y añadir:

```swift
@Test("la página de error habla inglés a quien usa Nada en inglés, y sigue sin dejar pasar HTML de la dirección")
func errorPageIsWrittenInEnglish() {
    let html = ErrorPage.html(url: URL(string: "https://example.invalid/?a=%3Cb%3E")!, reason: "<script>", language: .en)
    #expect(html.contains("<h1>Can't open example.invalid</h1>"))
    #expect(html.contains(">Retry</a>"))
    #expect(html.contains("lang=\"en\""))
    #expect(!html.contains("<script>"))
}
```

- [ ] **Step 2:** `swift test --filter PagesTests` → falla.
- [ ] **Step 3:** Convertir `ErrorPage` y todos los `ask(…)`, botones, `placeholderString` y títulos de órdenes de extensiones de los archivos listados. Los textos con datos (`¿Permitir que <sitio> use <dispositivo>?`) son funciones en `Strings` que devuelven `Text`; el dispositivo se traduce como frase entera por idioma, no pegando trozos.
- [ ] **Step 4:** `swift test` en verde, `swift build` sin avisos.
- [ ] **Step 5:** Commit `Show dialogs, extension prompts and the error page in English and Spanish`

---

### Task 8: La orden `nada` en la terminal

**Files:**
- Create: `Sources/NadaCore/Strings/Remote.swift`
- Modify: `Sources/NadaCore/Remote.swift:3-13` (`RemoteUsage`)
- Modify: `Sources/Nada/RemoteControl.swift:95-112`, `BrowserController+Remote.swift`
- Test: `Tests/NadaCoreTests/RemoteTests.swift`

**Interfaces:**
- Consumes: Task 1
- Produces: `RemoteUsage.text(_ language: Language) -> String` sustituye a la propiedad `text`.

- [ ] **Step 1: Test que falla**

```swift
@Test("la ayuda de la terminal lista las mismas cinco órdenes en los dos idiomas")
func usageListsEveryCommandInBothLanguages() {
    for language in Language.allCases {
        let text = RemoteUsage().text(language)
        for command in ["nada open", "nada tabs", "nada eval", "nada text", "nada screenshot"] {
            #expect(text.contains(command))
        }
    }
    #expect(RemoteUsage().text(.en).hasPrefix("usage:"))
    #expect(RemoteUsage().text(.es).hasPrefix("uso:"))
}
```

- [ ] **Step 2:** `swift test --filter RemoteTests` → falla.
- [ ] **Step 3:** Convertir la ayuda, los dos mensajes de `RemoteClient` y las respuestas de error de `BrowserController+Remote.swift`. El cliente usa `appLanguage`, que también vale en el ejecutable suelto.
- [ ] **Step 4:** `swift test` en verde.
- [ ] **Step 5:** Commit `Answer in English and Spanish from the terminal command`

---

### Task 9: Lo que pone macOS

**Files:**
- Modify: `App/Info.plist`
- Create: `App/en.lproj/InfoPlist.strings`, `App/es.lproj/InfoPlist.strings`
- Modify: `Makefile` (objetivo `app`)

- [ ] **Step 1:** En `Info.plist`: añadir `CFBundleDevelopmentRegion` = `en` y `CFBundleLocalizations` = `[en, es]`, y dejar en inglés los dos textos base («A website you opened wants to use the camera.» / «…the microphone.»).
- [ ] **Step 2:** Crear los dos `InfoPlist.strings` con `NSCameraUsageDescription` y `NSMicrophoneUsageDescription`. El español lleva los textos de hoy sin cambios.
- [ ] **Step 3:** En el `Makefile`, copiar `App/*.lproj` a `$(APP)/Contents/Resources/` antes de los `codesign`.
- [ ] **Step 4: Verificar.** `plutil -lint App/Info.plist App/en.lproj/InfoPlist.strings App/es.lproj/InfoPlist.strings` → `OK` en los tres. `make app` y luego `ls dist/Nada.app/Contents/Resources` → aparecen `en.lproj` y `es.lproj`; `codesign --verify --deep dist/Nada.app` → sin salida.
- [ ] **Step 5:** Commit `Declare English and Spanish so macOS and Sparkle follow the same language`

---

### Task 10: Repaso final

- [ ] **Step 1:** Buscar literales en español que hayan quedado:

```bash
grep -rnE '"([^"\\]|\\.)*[áéíóúñ¿«]([^"\\]|\\.)*"' Sources | grep -v 'NSLog\|Sources/NadaCore/Strings/'
```

Solo pueden salir: `Bookmarks.uncategorized`, los errores de `Config.swift` y `KeyBindings.swift` («línea …»), y `"descarga"` en `Pages.swift`. Cualquier otro se convierte y se commitea con la zona a la que pertenece.

- [ ] **Step 2:** `make test` en verde y `swift build -c release` sin avisos.
- [ ] **Step 3:** Abrir Nada en cada idioma y recorrer paleta, menús, ajustes y la página de error (una dirección `https://example.invalid`):

```bash
.build/release/Nada -AppleLanguages '(en)'
.build/release/Nada -AppleLanguages '(es)'
```

Anotar en el informe final lo que se ha visto y lo que no se ha podido comprobar a mano.
