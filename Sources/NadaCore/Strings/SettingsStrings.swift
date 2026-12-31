extension Strings {
    public static let searchEngine = Text(en: "Search engine", es: "Buscador")
    public static let theme = Text(en: "Theme", es: "Tema")
    public static let vimKeys = Text(en: "Vim keys", es: "Teclas vim")
    public static let adBlocking = Text(en: "Ad blocking", es: "Bloqueo de anuncios")
    public static let sync = Text(en: "Sync", es: "Sincronización")
    public static let syncHistory = Text(en: "Sync history", es: "Sincronizar historial")
    public static let syncOff = Text(en: "Off", es: "Desactivada")
    public static let syncWaiting = Text(en: "iCloud · waiting", es: "iCloud · esperando")
    public static let syncNow = Text(en: "now", es: "ahora")
    public static let cannotIdentifyThisMac = Text(en: "Can't identify this Mac", es: "No se puede identificar este Mac")
    public static let iCloudDriveIsOff = Text(en: "iCloud Drive is not turned on", es: "iCloud Drive no está activado")

    public static func syncHistoryValue(_ enabled: Bool) -> Text {
        enabled ? Text(en: "On", es: "Activado") : Text(en: "Off", es: "Desactivado")
    }

    public static func vimKeysHere(_ enabled: Bool, _ site: String) -> Text {
        enabled
            ? Text(en: "Turn off Vim keys on \(site)", es: "Desactivar teclas vim en \(site)")
            : Text(en: "Turn on Vim keys on \(site)", es: "Activar teclas vim en \(site)")
    }

    public static func adBlockingHere(_ enabled: Bool, _ site: String) -> Text {
        enabled
            ? Text(en: "Turn off ad blocking on \(site)", es: "Desactivar bloqueo de anuncios en \(site)")
            : Text(en: "Turn on ad blocking on \(site)", es: "Activar bloqueo de anuncios en \(site)")
    }

    public static func vimKeysValue(_ enabled: Bool) -> Text {
        enabled ? Text(en: "On", es: "Activadas") : Text(en: "Off", es: "Desactivadas")
    }

    public static func adBlockingValue(_ enabled: Bool) -> Text {
        enabled ? Text(en: "On", es: "Activado") : Text(en: "Off", es: "Desactivado")
    }

    public static func minutesAgo(_ minutes: Int) -> Text {
        Text(en: "\(minutes) min ago", es: "hace \(minutes) min")
    }

    public static func hoursAgo(_ hours: Int) -> Text {
        Text(en: "\(hours) h ago", es: "hace \(hours) h")
    }

    public static func cannotRead(_ what: String) -> Text {
        Text(en: "Can't read \(what)", es: "No se puede leer \(what)")
    }

    public static func cannotWrite(to folder: String) -> Text {
        Text(en: "Can't write to \(folder)", es: "No se puede escribir en \(folder)")
    }

    public static func couldNotInstall(_ what: String) -> Text {
        Text(en: "Couldn't install \(what)", es: "No se pudo instalar \(what)")
    }
}
