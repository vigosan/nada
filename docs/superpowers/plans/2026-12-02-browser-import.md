# Importar desde otro navegador: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Spec:** `docs/superpowers/specs/2026-12-02-browser-import-design.md`

## Global Constraints

- Navegadores: Chrome (`Google/Chrome`), Brave (`BraveSoftware/Brave-Browser`), Edge (`Microsoft Edge`), Arc (`Arc/User Data`), todos con perfil `Default`, y Safari (`~/Library/Safari`).
- Historial: como mucho 5000 páginas, las más recientes; sin páginas de resultados de búsqueda (ya lo filtra `History`).
- SQLite del sistema (`import SQLite3`), abierto con `SQLITE_OPEN_READONLY | SQLITE_OPEN_URI` y `?immutable=1`. Sin dependencias nuevas.
- Textos en inglés y español. Sin comentarios. Un commit por task. `swift test` sin avisos.

## Review Focus

1. Importar dos veces no duplica marcadores ni infla visitas. `importingTwiceChangesNothing` (Task 1).
2. Un marcador que ya está en Nada no cambia de categoría. `existingBookmarksStay` (Task 1).
3. Fechas de cada navegador bien convertidas. `chromiumAndSafariTimes` (Task 3).
4. Direcciones raras (`javascript:`, `chrome://`, sin esquema) no entran. `onlyWebAddressesAreImported` (Task 2).
5. Safari sin Acceso total al disco: aviso y nada a medias (a mano, si se puede).

### Task 1: Mezclar sin duplicar
`Bookmarks.absorb(_ imported: [Bookmark]) -> Int` (añadidos) y `History.absorb(_ imported: [HistoryEntry])` (máximo de visitas y de última visita; límite de capacidad). Tests `importingTwiceChangesNothing`, `existingBookmarksStay`, `historyKeepsTheLargest`. Commit `Merge imported bookmarks and history without duplicates`.

### Task 2: Leer marcadores
`BrowserImport.chromiumBookmarks(_ json: Data, browser: String) throws -> [Bookmark]`, `BrowserImport.safariBookmarks(_ plist: Data, readingList: String) throws -> [Bookmark]`. Solo `http` y `https`. Tests con archivos de prueba: carpetas anidadas a «A › B», raíz al nombre del navegador, lista de lectura, `onlyWebAddressesAreImported`. Commit `Read bookmarks from Chromium browsers and Safari`.

### Task 3: Leer el historial
`BrowserImport.chromiumHistory(at: URL) throws -> [HistoryEntry]`, `BrowserImport.safariHistory(at: URL) throws -> [HistoryEntry]`, con las fechas convertidas. Tests creando bases SQLite de prueba con el esquema real: `chromiumAndSafariTimes`, título de la visita más reciente en Safari, ocultas de Chromium fuera. Commit `Read history from Chromium browsers and Safari`.

### Task 4: Navegadores y textos
`ImportSource` (`chrome, brave, edge, arc, safari`) con nombre, carpeta, archivos; `ImportSource.available(home:fileExists:)`. Textos: «Import from %@» / «Importar de %@», resumen, aviso de Acceso total al disco. Línea en el último paso de la guía (`GuidePage.html(..., importFrom: String?)`). Commit `Find the browsers Nada can import from and mention them in the guide`.

### Task 5: En la app
Módulo `ImportModule` con una orden por navegador disponible; lee, mezcla en `history`, `visits` y `bookmarks`, guarda y avisa del resultado. Safari sin permiso: diálogo con «Abrir Ajustes del Sistema» (`x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles`). Comprobar a mano en una instancia aislada con el historial de Brave y Safari. Commit `Import bookmarks and history from other browsers from the palette`.
