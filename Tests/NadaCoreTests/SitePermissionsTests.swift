import Foundation
import Testing
@testable import NadaCore

@Suite("Nada recuerda por sitio lo que respondes a cámara y micrófono")
struct SitePermissionsTests {
    private let meet = "https://meet.example.com"

    @Test("cada origen decide por su cuenta: http, otro puerto u otro subdominio no heredan la cámara")
    func originsAreKeptApart() {
        #expect(SitePermissions.origin(scheme: "https", host: "meet.example.com", port: 0) == meet)
        #expect(SitePermissions.origin(scheme: "http", host: "localhost", port: 8080) == "http://localhost:8080")
        var permissions = SitePermissions()
        permissions.remember(.allow, for: meet, .camera)
        #expect(permissions.decision(for: "http://meet.example.com", .camera) == nil)
        #expect(permissions.decision(for: "https://meet.example.com:8443", .camera) == nil)
        #expect(permissions.decision(for: "https://example.com", .camera) == nil)
    }

    @Test("lo que se responde, permitir o no, se recuerda para no volver a preguntar")
    func aDecisionIsRemembered() {
        var permissions = SitePermissions()
        permissions.remember(.allow, for: meet, .camera)
        permissions.remember(.deny, for: meet, .microphone)
        #expect(permissions.decision(for: meet, .camera) == .allow)
        #expect(permissions.decision(for: meet, .microphone) == .deny)
    }

    @Test("pedir cámara y micrófono a la vez solo se responde solo si los dos están decididos, y un no gana")
    func bothDevicesNeedADecision() {
        var permissions = SitePermissions()
        permissions.remember(.allow, for: meet, .camera)
        #expect(permissions.decision(for: meet, .cameraAndMicrophone) == nil)
        permissions.remember(.allow, for: meet, .microphone)
        #expect(permissions.decision(for: meet, .cameraAndMicrophone) == .allow)
        permissions.remember(.deny, for: meet, .camera)
        #expect(permissions.decision(for: meet, .cameraAndMicrophone) == .deny)
        var both = SitePermissions()
        both.remember(.allow, for: meet, .cameraAndMicrophone)
        #expect(both.decision(for: meet, .camera) == .allow && both.decision(for: meet, .microphone) == .allow)
    }

    @Test("quitar un permiso hace que el sitio vuelva a preguntar")
    func forgettingAsksAgain() {
        var permissions = SitePermissions()
        permissions.remember(.allow, for: meet, .cameraAndMicrophone)
        permissions.forget(meet, .camera)
        #expect(permissions.decision(for: meet, .camera) == nil)
        #expect(permissions.decision(for: meet, .microphone) == .allow)
        #expect(permissions.all == [SitePermission(origin: meet, device: .microphone, decision: .allow)])
    }

    @Test("sobrevive a guardarse en disco y leerse al volver a abrir Nada")
    func survivesBeingSaved() throws {
        var permissions = SitePermissions()
        permissions.remember(.deny, for: "https://b.example", .microphone)
        permissions.remember(.allow, for: "https://a.example", .cameraAndMicrophone)
        let read = try JSONDecoder().decode(SitePermissions.self, from: JSONEncoder().encode(permissions))
        #expect(read == permissions)
        #expect(read.all.map(\.origin) == ["https://a.example", "https://a.example", "https://b.example"])
        #expect(read.all.first?.device == .camera)
    }

    @Test("la paleta enseña cada sitio con su permiso, en el idioma de la persona, y elegir uno lo quita")
    func permissionsAreListedAndForgotten() {
        var permissions = SitePermissions()
        permissions.remember(.allow, for: meet, .camera)
        permissions.remember(.deny, for: "http://localhost:8080", .microphone)
        let spanish = Palette.permissionItems(query: "", permissions: permissions, language: .es)
        #expect(spanish.map(\.title) == ["http://localhost:8080", "meet.example.com"])
        #expect(spanish.map(\.shortcut) == ["Micrófono · denegado", "Cámara · permitida"])
        #expect(spanish.last?.action == .forgetPermission(meet, .camera))
        let english = Palette.permissionItems(query: "meet", permissions: permissions, language: .en)
        #expect(english.map(\.shortcut) == ["Camera · allowed"])
    }

    @Test("los permisos se encuentran en la paleta y en el menú Historial, junto a borrar los datos de los sitios")
    func permissionsCommandIsFound() throws {
        #expect(Palette.items(query: "permisos de sitios", tabTitles: [], language: .es).first?.action == .openPermissions)
        #expect(Palette.items(query: "site permissions", tabTitles: [], language: .en).first?.action == .openPermissions)
        let history = try #require(MenuLayout.menus.first { $0.title == Strings.historyMenu })
        let names = history.entries.compactMap { entry -> String? in
            if case .command(let name, _) = entry { return name }
            return nil
        }
        #expect(names.suffix(2) == ["clear_site_data", "site_permissions"])
    }

    @Test("el archivo se guarda como JSON legible y se sigue leyendo aunque cambie el código, para no perder lo decidido")
    func fileFormatIsStable() throws {
        let saved = #"{"decisions":{"https://meet.example.com":{"camera":"allow","microphone":"deny"}}}"#
        let read = try JSONDecoder().decode(SitePermissions.self, from: Data(saved.utf8))
        #expect(read.decision(for: meet, .camera) == .allow)
        #expect(read.decision(for: meet, .microphone) == .deny)
    }
}
