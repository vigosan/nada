public enum CaptureDevice: String, Codable, CaseIterable, Sendable {
    case camera
    case microphone
    case cameraAndMicrophone
}

extension Strings {
    public static let ok = Text(en: "OK", es: "Aceptar")
    public static let cancel = Text(en: "Cancel", es: "Cancelar")
    public static let allow = Text(en: "Allow", es: "Permitir")
    public static let dontAllow = Text(en: "Don't Allow", es: "No permitir")
    public static let retry = Text(en: "Retry", es: "Reintentar")
    public static let allowThisTime = Text(en: "Allow This Time", es: "Permitir esta vez")
    public static let silenceDialogs = Text(en: "Don't show more dialogs from this page", es: "No mostrar más diálogos de esta página")
    public static let sitePermissions = Text(en: "Site permissions", es: "Permisos de sitios")
    public static let noSavedPermissions = Text(en: "No saved permissions", es: "No hay permisos guardados")

    public static func permissionState(_ device: CaptureDevice, _ decision: PermissionDecision) -> Text {
        switch (device, decision) {
        case (.camera, .allow): Text(en: "Camera · allowed", es: "Cámara · permitida")
        case (.camera, .deny): Text(en: "Camera · denied", es: "Cámara · denegada")
        case (.microphone, .allow): Text(en: "Microphone · allowed", es: "Micrófono · permitido")
        case (.microphone, .deny): Text(en: "Microphone · denied", es: "Micrófono · denegado")
        case (.cameraAndMicrophone, .allow): Text(en: "Camera and microphone · allowed", es: "Cámara y micrófono · permitidos")
        case (.cameraAndMicrophone, .deny): Text(en: "Camera and microphone · denied", es: "Cámara y micrófono · denegados")
        }
    }
    public static let pageClosedUnexpectedly = Text(
        en: "The page closed unexpectedly.",
        es: "La página se ha cerrado inesperadamente."
    )
    public static let someoneCouldBeImpersonating = Text(
        en: "Someone could be impersonating the site or reading what you send.",
        es: "Alguien podría estar suplantando el sitio o leyendo lo que envías."
    )
    public static let continueAnyway = Text(en: "Continue Anyway", es: "Continuar de todos modos")
    public static let user = Text(en: "User", es: "Usuario")
    public static let password = Text(en: "Password", es: "Contraseña")
    public static let signIn = Text(en: "Sign In", es: "Entrar")
    public static let couldNotChangeDefaultBrowser = Text(
        en: "Couldn't change the default browser",
        es: "No se pudo cambiar el navegador por defecto"
    )
    public static let clearSiteDataQuestion = Text(en: "Clear cookies and site data?", es: "¿Borrar cookies y datos de sitios?")
    public static let clearSiteDataDetail = Text(
        en: "You will be signed out everywhere and what sites have saved on this Mac will be deleted.",
        es: "Se cerrarán todas tus sesiones y se borrará lo que los sitios han guardado en este Mac."
    )
    public static let clearHistoryQuestion = Text(en: "Clear the history?", es: "¿Borrar el historial?")
    public static let clearHistoryDetail = Text(
        en: "The pages you have visited and the closed tabs that can be reopened will be forgotten. This can't be undone.",
        es: "Se olvidarán las páginas que has visitado y las pestañas cerradas que se pueden reabrir. No se puede deshacer."
    )
    public static let clear = Text(en: "Clear", es: "Borrar")
    public static let theFile = Text(en: "the file", es: "el archivo")
    public static let downloadsWillBeCancelled = Text(en: "If you quit now they will be cancelled.", es: "Si sales ahora se cancelarán.")
    public static let keepDownloading = Text(en: "Keep Downloading", es: "Seguir descargando")
    public static let quit = Text(en: "Quit", es: "Salir")
    public static let installExtensionOfThisPage = Text(en: "Install this page's extension", es: "Instalar la extensión de esta página")
    public static let openExtensionsFolder = Text(en: "Open extensions folder", es: "Abrir carpeta de extensiones")
    public static let extensionWillBeDeleted = Text(en: "The extension will be deleted from Nada.", es: "Se borrará la extensión de Nada.")
    public static let remove = Text(en: "Remove", es: "Quitar")
    public static let install = Text(en: "Install", es: "Instalar")
    public static let dontInstall = Text(en: "Don't Install", es: "No instalar")
    public static let notAnExtensionPage = Text(en: "This page is not an extension's", es: "Esta página no es de una extensión")
    public static let openTheStorePage = Text(
        en: "Open the extension's page on chromewebstore.google.com and run the command again.",
        es: "Abre la página de la extensión en chromewebstore.google.com y repite la orden."
    )
    public static let couldNotInstallExtension = Text(en: "Couldn't install the extension", es: "No se pudo instalar la extensión")

    public static func openInApp(_ app: String) -> Text {
        Text(en: "Open \(app)?", es: "¿Abrir \(app)?")
    }

    public static func wantsToOpenApp(_ site: String) -> Text {
        Text(en: "\(site) wants to open a link in this app.", es: "\(site) quiere abrir un enlace en esta app.")
    }

    public static func noAppForLink(_ scheme: String) -> Text {
        Text(en: "There is no app for \(scheme): links", es: "No hay ninguna app para los enlaces \(scheme):")
    }

    public static let unsavedChanges = Text(en: "Leave without saving?", es: "¿Salir sin guardar?")
    public static let leave = Text(en: "Leave", es: "Salir")
    public static let stay = Text(en: "Stay", es: "Quedarse")

    public static func changesWouldBeLost(in sites: [String]) -> Text {
        let names = sites.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        let shown = names.prefix(3).joined(separator: ", ")
        let hidden = names.count - 3
        return Text(
            en: "Unsaved changes would be lost in \(shown)\(hidden > 0 ? " and \(hidden) more" : "").",
            es: "Se perderían los cambios sin guardar en \(shown)\(hidden > 0 ? " y \(hidden) más" : "")."
        )
    }

    public static func silentPageDetail(_ site: String) -> Text {
        Text(
            en: "\(site) isn't responding, and what you typed there could be lost.",
            es: "\(site) no responde y lo que has escrito ahí se puede perder."
        )
    }

    public static func unsavedChangesDetail(_ site: String) -> Text {
        Text(
            en: "\(site) says there are changes that haven't been saved.",
            es: "\(site) avisa de que hay cambios sin guardar."
        )
    }

    public static func forbiddenPort(_ port: Int) -> Text {
        Text(
            en: "Port \(port) is reserved for other services, so web pages can't use it.",
            es: "El puerto \(port) está reservado para otros servicios y las webs no pueden usarlo."
        )
    }

    public static func cannotOpen(_ site: String) -> Text {
        Text(en: "Can't open \(site)", es: "No se puede abrir \(site)")
    }

    public static func allowCapture(host: String, _ device: CaptureDevice) -> Text {
        switch device {
        case .camera:
            Text(en: "Allow \(host) to use the camera?", es: "¿Permitir que \(host) use la cámara?")
        case .microphone:
            Text(en: "Allow \(host) to use the microphone?", es: "¿Permitir que \(host) use el micrófono?")
        case .cameraAndMicrophone:
            Text(
                en: "Allow \(host) to use the camera and microphone?",
                es: "¿Permitir que \(host) use la cámara y el micrófono?"
            )
        }
    }

    public static func invalidCertificate(_ host: String) -> Text {
        Text(en: "The certificate of \(host) is not valid", es: "El certificado de \(host) no es válido")
    }

    public static func asksForCredentials(_ host: String) -> Text {
        Text(en: "\(host) asks for a user and password", es: "\(host) pide usuario y contraseña")
    }

    public static func couldNotDownload(_ name: String) -> Text {
        Text(en: "Couldn't download \(name)", es: "No se pudo descargar \(name)")
    }

    public static func downloadsInProgress(_ count: Int) -> Text {
        count == 1
            ? Text(en: "A download is in progress", es: "Hay una descarga en curso")
            : Text(en: "\(count) downloads are in progress", es: "Hay \(count) descargas en curso")
    }

    public static func extensionCommand(_ name: String) -> Text {
        Text(en: "Extension: \(name)", es: "Extensión: \(name)")
    }

    public static func removeExtension(_ name: String) -> Text {
        Text(en: "Remove extension: \(name)", es: "Quitar extensión: \(name)")
    }

    public static func removeQuestion(_ name: String) -> Text {
        Text(en: "Remove \"\(name)\"?", es: "¿Quitar «\(name)»?")
    }

    public static func asksForPermission(_ name: String) -> Text {
        Text(en: "\"\(name)\" asks for permission", es: "«\(name)» pide permiso")
    }

    public static func installQuestion(_ name: String) -> Text {
        Text(en: "Install \"\(name)\"?", es: "¿Instalar «\(name)»?")
    }

    public static func installFromAnotherMacQuestion(_ name: String) -> Text {
        Text(
            en: "Another of your Macs has \"\(name)\". Install it on this one too?",
            es: "Otro de tus Macs tiene «\(name)». ¿Instalarla también en este?"
        )
    }

    public static let update = Text(en: "Update", es: "Actualizar")
    public static let dontUpdate = Text(en: "Don't Update", es: "No actualizar")

    public static func updateWantsMoreQuestion(_ name: String) -> Text {
        Text(
            en: "Update \"\(name)\"? The new version asks for more permissions.",
            es: "¿Actualizar «\(name)»? La versión nueva pide más permisos."
        )
    }

    public static func updateWantsMoreDetail(_ access: String) -> Text {
        Text(
            en: "What it adds: \(access)\n\nIf you don't update, the version you have keeps working.",
            es: "Lo que añade: \(access)\n\nSi no la actualizas, la versión que tienes sigue funcionando."
        )
    }

    public static func extensionCanReadPages(permissions: String) -> Text {
        Text(
            en: "It will be able to read and change the pages you visit.\n\nPermissions: \(permissions)",
            es: "Podrá leer y cambiar las páginas que visites.\n\nPermisos: \(permissions)"
        )
    }
}
