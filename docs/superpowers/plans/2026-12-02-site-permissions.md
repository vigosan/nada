# Permisos de sitios: plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Recordar por sitio la respuesta a cámara y micrófono, y verla y quitarla desde la paleta.

**Spec:** `docs/superpowers/specs/2026-12-02-site-permissions-design.md`

## Global Constraints

- Origen: `esquema://host`, más `:puerto` si WebKit da un puerto distinto de 0.
- Archivo `Nada/permissions.json` en Application Support. No se sincroniza.
- Ventanas privadas: ni se consulta ni se guarda.
- Orden `site_permissions`, «Site permissions» / «Permisos de sitios», en el menú Historial tras `clear_site_data`. Sin atajo.
- Sin comentarios. Un commit por task. `swift test` sin avisos.

## Review Focus

1. Dos orígenes del mismo dominio (`http` y `https`, otro puerto) no comparten permiso. `originsAreKeptApart`.
2. Petición de cámara y micrófono a la vez con solo uno decidido: se pregunta. `bothDevicesNeedADecision`.
3. «Permitir esta vez» no guarda nada (comprobación a mano: el aviso vuelve a salir).
4. Archivo ilegible: no se sobrescribe (misma guarda que `Library`).

---

### Task 1: La lista de permisos

**Files:** Create `Sources/NadaCore/SitePermissions.swift`; modify `Sources/NadaCore/Strings/DialogStrings.swift` (`CaptureDevice: String, Codable, CaseIterable`). Test `Tests/NadaCoreTests/SitePermissionsTests.swift`.

```swift
public enum PermissionDecision: String, Codable, Sendable { case allow, deny }
public struct SitePermission: Equatable, Sendable { public let origin: String; public let device: CaptureDevice; public let decision: PermissionDecision }
public struct SitePermissions: Codable, Equatable {
    public init()
    public static func origin(scheme: String, host: String, port: Int) -> String
    public func decision(for origin: String, _ device: CaptureDevice) -> PermissionDecision?
    public mutating func remember(_ decision: PermissionDecision, for origin: String, _ device: CaptureDevice)
    public mutating func forget(_ origin: String, _ device: CaptureDevice)
    public var all: [SitePermission]
}
```

`cameraAndMicrophone` se guarda como dos entradas; al consultarlo: `deny` si alguno está denegado, `allow` si los dos están permitidos, `nil` en otro caso. `all` va ordenado por origen y luego cámara antes que micrófono.

Tests: `originsAreKeptApart`, `aDecisionIsRemembered`, `bothDevicesNeedADecision`, `forgettingAsksAgain`, `survivesBeingSaved` (codificar y decodificar). Commit `Remember camera and microphone decisions per site`.

### Task 2: Verlos y quitarlos en la paleta

**Files:** Modify `Palette.swift` (`PaletteAction.openPermissions`, `.forgetPermission(String, CaptureDevice)`, `Palette.permissionItems(query:permissions:language:)`), `KeyBindings.swift`, `MenuLayout.swift`, `Strings/DialogStrings.swift`. Test `SitePermissionsTests`.

Cada fila: título = origen sin `https://`; atajo = «Cámara · permitida» / «Camera · allowed», etc. Acción `.forgetPermission`.

Tests: `permissionsAreListedAndForgotten` (es y en), `permissionsCommandIsFound` (paleta y menú Historial). Commit `List and forget site permissions from the palette`.

### Task 3: En la app

**Files:** Modify `Sources/Nada/Library.swift` (cargar y guardar `permissions`), `BrowserController+Pages.swift` (consultar antes de preguntar; tres botones; guardar), `BrowserController.swift` (modo de paleta `.permissions`, placeholder «No hay permisos guardados» / «No saved permissions», acciones).

Comprobar a mano lo que se pueda. Commit `Ask for camera and microphone once per site and allow just this time`.
