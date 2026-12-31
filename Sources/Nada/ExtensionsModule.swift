import AppKit
import NadaCore
import WebKit

final class ExtensionsModule: NSObject, BrowserModule, WKWebExtensionControllerDelegate, WKScriptMessageHandlerWithReply {
    static let folder = URL.applicationSupportDirectory.appending(path: "Nada/extensions")
    private static let popupCommand = "_execute_action"

    let controller: WKWebExtensionController
    private(set) var contexts: [WKWebExtensionContext] = []
    weak var browser: BrowserController? {
        didSet { browser.map(windows.add) }
    }

    private let windows = NSHashTable<BrowserController>.weakObjects()
    private let storePages = NSHashTable<WKUserContentController>.weakObjects()
    private var connections: [ObjectIdentifier: NativeConnection] = [:]
    private var startup: Task<Void, Never>?
    var onChange: () -> Void = {}

    override init() {
        let pages = WKWebViewConfiguration()
        pages.applicationNameForUserAgent = ExtensionShim.userAgentSuffix
        pages.userContentController.addUserScript(
            WKUserScript(source: ExtensionShim.script, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        )
        let configuration = WKWebExtensionController.Configuration.default()
        configuration.webViewConfiguration = pages
        controller = WKWebExtensionController(configuration: configuration)
        super.init()
        controller.delegate = self
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            self?.handleShortcut(event) == true ? nil : event
        }
        ExtensionUpdates.apply(from: ExtensionUpdates.folder, to: Self.folder)
        let folders = ((try? FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: nil)) ?? [])
            .filter { FileManager.default.fileExists(atPath: $0.appending(path: "manifest.json").path) }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        startup = Task { @MainActor in
            for folder in folders { await load(folder) }
        }
        Task { @MainActor [weak self] in
            await self?.startup?.value
            while let self {
                await checkForUpdates()
                try? await Task.sleep(for: .seconds(3600))
            }
        }
    }

    var commands: [ModuleCommand] {
        contexts.flatMap { context in
            [
                ModuleCommand(
                    id: "extension:\(context.uniqueIdentifier)",
                    title: Strings.extensionCommand(name(of: context))[appLanguage],
                    shortcut: shortcut(of: context.commands.first { $0.id == Self.popupCommand })
                ),
            ] + context.commands.filter { $0.id != Self.popupCommand }.map {
                ModuleCommand(
                    id: "extension.command:\(context.uniqueIdentifier):\($0.id)",
                    title: "\(name(of: context)): \($0.title)",
                    shortcut: shortcut(of: $0)
                )
            }
        } + contexts.map {
            ModuleCommand(id: "extensions.remove:\($0.uniqueIdentifier)", title: Strings.removeExtension(name(of: $0))[appLanguage])
        } + [
            ModuleCommand(id: "extensions.install", title: Strings.installExtensionOfThisPage[appLanguage]),
            ModuleCommand(id: "extensions.folder", title: Strings.openExtensionsFolder[appLanguage]),
        ]
    }

    var settings: [Setting] {
        []
    }

    func configure(_ configuration: WKWebViewConfiguration) {
        configuration.webExtensionController = controller
        let content = configuration.userContentController
        guard !storePages.contains(content) else { return }
        storePages.add(content)
        content.addScriptMessageHandler(self, contentWorld: .page, name: ChromeStore.installMessage)
        content.addUserScript(WKUserScript(source: ChromeStore.pageScript, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page))
    }

    func userContentController(
        _ controller: WKUserContentController,
        didReceive message: WKScriptMessage,
        replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void
    ) {
        guard message.frameInfo.isMainFrame, message.frameInfo.securityOrigin.host == "chromewebstore.google.com",
              let identifier = (message.body as? String).flatMap(ChromeStore.identifier(in:)) else {
            replyHandler(false, nil)
            return
        }
        Task { @MainActor in replyHandler(await install(identifier), nil) }
    }

    func run(_ commandID: String) {
        if commandID == "extensions.install" {
            install()
            return
        }
        if commandID == "extensions.folder" {
            try? FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
            NSWorkspace.shared.open(Self.folder)
            return
        }
        if let removed = contexts.first(where: { "extensions.remove:\($0.uniqueIdentifier)" == commandID }) {
            remove(removed)
            return
        }
        for context in contexts {
            if let command = context.commands.first(where: { "extension.command:\(context.uniqueIdentifier):\($0.id)" == commandID }) {
                context.performCommand(command)
                return
            }
        }
        contexts.first { "extension:\($0.uniqueIdentifier)" == commandID }?.performAction(for: browser?.focusedPane)
    }

    private func shortcut(of command: WKWebExtension.Command?) -> String {
        guard let command, let key = command.activationKey else { return "" }
        let names: [(NSEvent.ModifierFlags, String)] = [(.control, "ctrl"), (.option, "opt"), (.shift, "shift"), (.command, "cmd")]
        let combo = names.filter { command.modifierFlags.contains($0.0) }.map(\.1) + [key]
        return KeyCombo(combo.joined(separator: "+"))?.label ?? ""
    }

    func handleShortcut(_ event: NSEvent) -> Bool {
        guard event.window === browser?.window, !claimed(event, by: NSApp.mainMenu) else { return false }
        return contexts.contains { $0.performCommand(for: event) }
    }

    private func claimed(_ event: NSEvent, by menu: NSMenu?) -> Bool {
        let modifiers: NSEvent.ModifierFlags = [.command, .shift, .option, .control]
        let key = event.charactersIgnoringModifiers?.lowercased()
        return menu?.items.contains { item in
            if claimed(event, by: item.submenu) { return true }
            guard !item.keyEquivalent.isEmpty, item.keyEquivalent.lowercased() == key else { return false }
            var wanted = item.keyEquivalentModifierMask.intersection(modifiers)
            if item.keyEquivalent != item.keyEquivalent.lowercased() { wanted.insert(.shift) }
            return wanted == event.modifierFlags.intersection(modifiers)
        } ?? false
    }

    func closed(_ closing: BrowserController) {
        windows.remove(closing)
        if browser === closing { browser = windows.allObjects.first }
    }

    private func name(of context: WKWebExtensionContext) -> String {
        context.webExtension.displayShortName ?? context.webExtension.displayName ?? context.uniqueIdentifier
    }

    private func remove(_ context: WKWebExtensionContext) {
        browser?.ask(
            Strings.removeQuestion(name(of: context))[appLanguage],
            detail: Strings.extensionWillBeDeleted[appLanguage],
            buttons: [Strings.remove[appLanguage], Strings.cancel[appLanguage]]
        ) { [weak self] response in
            guard let self, response == .alertFirstButtonReturn else { return }
            discard(context)
            onChange()
        }
    }

    private func discard(_ context: WKWebExtensionContext) {
        try? controller.unload(context)
        contexts.removeAll { $0 === context }
        try? FileManager.default.removeItem(at: Self.folder.appending(path: context.uniqueIdentifier))
    }

    var installedStoreExtensions: Set<String> {
        get throws {
            Set(try LocalFile.contents(of: Self.folder)
                .filter { ChromeStore.identifier(in: $0.lastPathComponent) == $0.lastPathComponent }
                .filter { FileManager.default.fileExists(atPath: $0.appending(path: "manifest.json").path) }
                .map(\.lastPathComponent))
        }
    }

    @MainActor
    func sync(installed: Set<String>) async -> Set<String> {
        await startup?.value
        guard let present = try? installedStoreExtensions else { return [] }
        var declined: Set<String> = []
        for identifier in installed.subtracting(present).sorted() {
            do {
                let unpacked = try await download(identifier)
                guard let browser else { continue }
                let webExtension = try await WKWebExtension(resourceBaseURL: unpacked)
                let answer = await withCheckedContinuation { continuation in
                    browser.ask(
                        Strings.installFromAnotherMacQuestion(webExtension.displayName ?? identifier)[appLanguage],
                        detail: detail(of: webExtension),
                        buttons: [Strings.dontInstall[appLanguage], Strings.install[appLanguage]]
                    ) { continuation.resume(returning: $0) }
                }
                guard answer == .alertSecondButtonReturn else {
                    declined.insert(identifier)
                    continue
                }
                try await replace(identifier, with: unpacked)
            } catch {
                NSLog("La extensión %@ no se pudo instalar: %@", identifier, "\(error)")
            }
        }
        for identifier in present.subtracting(installed) {
            if let context = contexts.first(where: { $0.uniqueIdentifier == identifier }) {
                discard(context)
            } else {
                try? FileManager.default.removeItem(at: Self.folder.appending(path: identifier))
            }
        }
        return declined
    }

    private func detail(of webExtension: WKWebExtension) -> String {
        let wanted = webExtension.requestedPermissions.map(\.rawValue).sorted().joined(separator: ", ")
        return Strings.extensionCanReadPages(permissions: wanted)[appLanguage]
    }

    func webExtensionController(
        _ controller: WKWebExtensionController,
        openWindowsFor extensionContext: WKWebExtensionContext
    ) -> [any WKWebExtensionWindow] {
        windows.allObjects
    }

    func webExtensionController(
        _ controller: WKWebExtensionController,
        focusedWindowFor extensionContext: WKWebExtensionContext
    ) -> (any WKWebExtensionWindow)? {
        browser
    }

    func webExtensionController(
        _ controller: WKWebExtensionController,
        presentActionPopup action: WKWebExtension.Action,
        for context: WKWebExtensionContext,
        completionHandler: @escaping ((any Error)?) -> Void
    ) {
        guard let popover = action.popupPopover, let view = browser?.window.contentView else {
            completionHandler(CocoaError(.featureUnsupported))
            return
        }
        let anchor = NSRect(x: view.bounds.maxX - 40, y: view.bounds.maxY - 40, width: 1, height: 1)
        popover.show(relativeTo: anchor, of: view, preferredEdge: .minY)
        completionHandler(nil)
    }

    func changeSetting(_ settingID: String) {}

    func webExtensionController(
        _ controller: WKWebExtensionController,
        openNewTabUsing configuration: WKWebExtension.TabConfiguration,
        for context: WKWebExtensionContext,
        completionHandler: @escaping ((any WKWebExtensionTab)?, (any Error)?) -> Void
    ) {
        completionHandler(open(configuration.url, for: context), nil)
    }

    func webExtensionController(
        _ controller: WKWebExtensionController,
        openOptionsPageFor context: WKWebExtensionContext,
        completionHandler: @escaping ((any Error)?) -> Void
    ) {
        _ = open(context.optionsPageURL, for: context)
        completionHandler(nil)
    }

    func webExtensionController(
        _ controller: WKWebExtensionController,
        promptForPermissions permissions: Set<WKWebExtension.Permission>,
        in tab: (any WKWebExtensionTab)?,
        for context: WKWebExtensionContext,
        completionHandler: @escaping (Set<WKWebExtension.Permission>, Date?) -> Void
    ) {
        confirm(permissions.map(\.rawValue).sorted(), for: context) { completionHandler($0 ? permissions : [], nil) }
    }

    func webExtensionController(
        _ controller: WKWebExtensionController,
        promptForPermissionToAccess urls: Set<URL>,
        in tab: (any WKWebExtensionTab)?,
        for context: WKWebExtensionContext,
        completionHandler: @escaping (Set<URL>, Date?) -> Void
    ) {
        confirm(urls.compactMap { $0.host() }.sorted(), for: context) { completionHandler($0 ? urls : [], nil) }
    }

    func webExtensionController(
        _ controller: WKWebExtensionController,
        promptForPermissionMatchPatterns matchPatterns: Set<WKWebExtension.MatchPattern>,
        in tab: (any WKWebExtensionTab)?,
        for context: WKWebExtensionContext,
        completionHandler: @escaping (Set<WKWebExtension.MatchPattern>, Date?) -> Void
    ) {
        confirm(matchPatterns.map(\.string).sorted(), for: context) { completionHandler($0 ? matchPatterns : [], nil) }
    }

    func webExtensionController(
        _ controller: WKWebExtensionController,
        connectUsing port: WKWebExtension.MessagePort,
        for context: WKWebExtensionContext,
        completionHandler: @escaping ((any Error)?) -> Void
    ) {
        guard let connection = connect(to: port.applicationIdentifier, for: context) else {
            completionHandler(CocoaError(.fileNoSuchFile))
            return
        }
        let key = ObjectIdentifier(connection)
        connection.onMessage = { port.sendMessage($0) { _ in } }
        connection.onClose = { [weak self] in
            self?.connections[key] = nil
            if !port.isDisconnected { port.disconnect() }
        }
        port.messageHandler = { message, _ in message.map(connection.send) }
        port.disconnectHandler = { _ in connection.close() }
        completionHandler(nil)
    }

    func webExtensionController(
        _ controller: WKWebExtensionController,
        sendMessage message: Any,
        toApplicationWithIdentifier applicationIdentifier: String?,
        for context: WKWebExtensionContext,
        replyHandler: @escaping (Any?, (any Error)?) -> Void
    ) {
        guard let connection = connect(to: applicationIdentifier, for: context) else {
            replyHandler(nil, CocoaError(.fileNoSuchFile))
            return
        }
        let key = ObjectIdentifier(connection)
        var answered = false
        connection.onMessage = { reply in
            answered = true
            replyHandler(reply, nil)
            connection.close()
        }
        connection.onClose = { [weak self] in
            self?.connections[key] = nil
            if !answered { replyHandler(nil, CocoaError(.fileReadUnknown)) }
        }
        connection.send(message)
    }

    private func connect(to application: String?, for context: WKWebExtensionContext) -> NativeConnection? {
        guard let host = NativeConnection.host(named: application, for: context.uniqueIdentifier) else {
            NSLog("Mensajería nativa: no hay ayudante %@ para %@", application ?? "-", context.uniqueIdentifier)
            return nil
        }
        let connection: NativeConnection
        do {
            connection = try NativeConnection(host)
        } catch {
            NSLog("Mensajería nativa: %@ no arrancó: %@", host.path, "\(error)")
            return nil
        }
        NSLog("Mensajería nativa: conectado %@ para %@", host.path, context.uniqueIdentifier)
        connections[ObjectIdentifier(connection)] = connection
        return connection
    }

    private func open(_ url: URL?, for context: WKWebExtensionContext) -> Pane? {
        let own = url?.scheme == context.baseURL.scheme && url?.host() == context.baseURL.host()
        return browser?.openExtensionPage(url, configuration: own ? context.webViewConfiguration : nil)
    }

    private func confirm(_ wanted: [String], for context: WKWebExtensionContext, completion: @escaping (Bool) -> Void) {
        guard let browser else {
            completion(false)
            return
        }
        browser.ask(
            Strings.asksForPermission(name(of: context))[appLanguage],
            detail: wanted.joined(separator: "\n"),
            buttons: [Strings.allow[appLanguage], Strings.dontAllow[appLanguage]]
        ) {
            completion($0 == .alertFirstButtonReturn)
        }
    }

    private func install() {
        guard let browser else { return }
        guard let identifier = browser.focusedPane?.webView.url.flatMap({ ChromeStore.identifier(in: $0.absoluteString) }) else {
            browser.ask(
                Strings.notAnExtensionPage[appLanguage],
                detail: Strings.openTheStorePage[appLanguage],
                buttons: [Strings.ok[appLanguage]]
            ) { _ in }
            return
        }
        Task { @MainActor in _ = await install(identifier) }
    }

    @MainActor
    private func install(_ identifier: String) async -> Bool {
        guard let browser else { return false }
        do {
            let unpacked = try await download(identifier)
            let webExtension = try await WKWebExtension(resourceBaseURL: unpacked)
            let name = webExtension.displayName ?? identifier
            let response = await withCheckedContinuation { continuation in
                browser.ask(
                    Strings.installQuestion(name)[appLanguage],
                    detail: detail(of: webExtension),
                    buttons: [Strings.install[appLanguage], Strings.cancel[appLanguage]]
                ) { continuation.resume(returning: $0) }
            }
            guard response == .alertFirstButtonReturn else { return false }
            try await replace(identifier, with: unpacked)
            onChange()
            return true
        } catch {
            browser.ask(
                Strings.couldNotInstallExtension[appLanguage],
                detail: error.localizedDescription,
                buttons: [Strings.ok[appLanguage]]
            ) { _ in }
            return false
        }
    }

    func download(_ identifier: String) async throws -> URL {
        let (package, _) = try await URLSession.shared.data(from: ChromeStore.download(identifier))
        guard let archive = ChromeStore.archive(in: package) else { throw CocoaError(.fileReadCorruptFile) }
        let unpacked = FileManager.default.temporaryDirectory.appending(path: "nada-\(identifier)")
        try? FileManager.default.removeItem(at: unpacked)
        try unpack(archive, into: unpacked)
        return unpacked
    }

    private func unpack(_ archive: Data, into folder: URL) throws {
        let file = folder.appendingPathExtension("zip")
        try archive.write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        let ditto = Process()
        ditto.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        ditto.arguments = ["-x", "-k", file.path, folder.path]
        try ditto.run()
        ditto.waitUntilExit()
        guard ditto.terminationStatus == 0 else { throw CocoaError(.fileReadCorruptFile) }
    }

    @MainActor
    private func replace(_ identifier: String, with unpacked: URL) async throws {
        let folder = Self.folder.appending(path: identifier)
        if let loaded = contexts.first(where: { $0.uniqueIdentifier == identifier }) {
            try controller.unload(loaded)
            contexts.removeAll { $0 === loaded }
        }
        try FileManager.default.createDirectory(at: Self.folder, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.moveItem(at: unpacked, to: folder)
        await load(folder)
    }

    private func supplyMissingAPIs(in folder: URL) throws {
        try ExtensionShim.script.write(to: folder.appending(path: ExtensionShim.shimFile), atomically: true, encoding: .utf8)
        let manifest = folder.appending(path: "manifest.json")
        guard let wrapped = try ExtensionShim.wrapping(Data(contentsOf: manifest)) else { return }
        try wrapped.worker.write(to: folder.appending(path: ExtensionShim.workerFile), atomically: true, encoding: .utf8)
        try wrapped.manifest.write(to: manifest)
    }

    @MainActor
    private func load(_ folder: URL) async {
        do {
            try supplyMissingAPIs(in: folder)
            let webExtension = try await WKWebExtension(resourceBaseURL: folder)
            let context = WKWebExtensionContext(for: webExtension)
            context.uniqueIdentifier = folder.lastPathComponent
            context.isInspectable = true
            for permission in webExtension.requestedPermissions {
                context.setPermissionStatus(.grantedExplicitly, for: permission)
            }
            for pattern in webExtension.allRequestedMatchPatterns {
                context.setPermissionStatus(.grantedExplicitly, for: pattern)
            }
            try controller.load(context)
            contexts.append(context)
            if webExtension.hasBackgroundContent {
                try await context.loadBackgroundContent()
            }
            NSLog("Extensión cargada: %@", webExtension.displayName ?? folder.lastPathComponent)
        } catch {
            NSLog("La extensión %@ no se pudo cargar: %@", folder.lastPathComponent, "\(error)")
        }
    }
}
