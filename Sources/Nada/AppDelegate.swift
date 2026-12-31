import AppKit
import NadaCore
import Sparkle

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var browsers: [BrowserController] = []
    private let library = Library()
    private static let sessionFile = URL.applicationSupportDirectory.appending(path: "Nada/session.json")
    private var sessionSave: DispatchWorkItem?
    private var remote: RemoteServer?
    private var remoteAccess = RemoteAccess.off
    private lazy var extensions = ExtensionsModule()
    private lazy var sync = SyncModule(
        library: library,
        extensions: extensions,
        reloadConfig: { [weak self] in self?.reloadConfig() },
        preferencesChanged: { [weak self] in self?.modules.forEach { $0.preferencesChanged() } }
    )
    private lazy var modules: [BrowserModule] = [
        AdBlockModule(),
        VimKeysModule(
            openInPane: { [weak self] url, webView in self?.browsers.forEach { $0.openInPane(url, from: webView) } },
            onHints: { [weak self] what, webView in self?.browsers.forEach { $0.tour.hintsChanged(what, in: webView) } }
        ),
        PageEditsModule { [weak self] webView in self?.browsers.forEach { $0.edited(webView) } },
        extensions,
        sync,
        ImportModule(library: library) { [weak self] message, detail, buttons, completion in
            self?.browser?.ask(message, detail: detail, buttons: buttons, completion: completion)
        },
    ]
    private var browser: BrowserController? {
        browsers.first { $0.window.isKeyWindow } ?? browsers.first { $0.window.isMainWindow } ?? browsers.last
    }
    private var menuActions: [PaletteAction] = []
    private let updater = Bundle.main.bundleIdentifier.map { _ in
        SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
    }

    private let systemItems: [String: (action: Selector, key: String, modifiers: NSEvent.ModifierFlags, symbol: String)] = [
        "about": (#selector(NSApplication.orderFrontStandardAboutPanel(_:)), "", [], "info.circle"),
        "hide": (#selector(NSApplication.hide(_:)), "h", .command, "eye.slash"),
        "hideOthers": (#selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option], "eye.slash"),
        "showAll": (#selector(NSApplication.unhideAllApplications(_:)), "", [], "eye"),
        "quit": (#selector(NSApplication.terminate(_:)), "q", .command, "power"),
        "undo": (Selector(("undo:")), "z", .command, "arrow.uturn.backward"),
        "redo": (Selector(("redo:")), "z", [.command, .shift], "arrow.uturn.forward"),
        "cut": (#selector(NSText.cut(_:)), "x", .command, "scissors"),
        "copy": (#selector(NSText.copy(_:)), "c", .command, "document.on.document"),
        "paste": (#selector(NSText.paste(_:)), "v", .command, "document.on.clipboard"),
        "selectAll": (#selector(NSText.selectAll(_:)), "a", .command, "character.textbox"),
        "minimize": (#selector(NSWindow.performMiniaturize(_:)), "m", .command, "minus.rectangle"),
        "zoom": (#selector(NSWindow.performZoom(_:)), "", [], "arrow.up.left.and.arrow.down.right.rectangle"),
        "updates": (#selector(SPUStandardUpdaterController.checkForUpdates(_:)), "", [], "arrow.down.circle"),
        "support": (#selector(openSupport(_:)), "", [], "questionmark.circle"),
    ]

    func applicationDidFinishLaunching(_ notification: Notification) {
        let config = loadConfig()
        Theme.load(config)
        let browser = restoreWindows(config)
        listen(config)
        NSApp.mainMenu = mainMenu(config.keyBindings)
        if config.startsMaximized { browser.window.zoom(nil) }
        if config.startsFullscreen { browser.window.toggleFullScreen(nil) }
        NSApp.activate()
        let errors = config.errors + Theme.problems
        if !errors.isEmpty {
            let shortcut = config.keyBindings.label(for: .reloadConfig)
            browser.show(notice: Strings.configHasErrors(errors.count, shortcut: shortcut)[appLanguage], for: 6)
        }
        sync.sync(retrying: true)
    }

    private func restoreWindows(_ config: Config) -> BrowserController {
        let saved = try? JSONDecoder().decode(Session.self, from: Data(contentsOf: Self.sessionFile))
        let windows = config.restoresWindows ? saved?.windows ?? [] : []
        let first = openWindow(config, isPrivate: false, session: windows.first, showsGuide: Guide.showsOnLaunch(
            shown: UserDefaults.standard.bool(forKey: "guide.shown"),
            hasSession: saved?.tabs.isEmpty == false,
            hasHistory: !library.history.entries.isEmpty,
            isPrivate: false
        ))
        windows.dropFirst().forEach { openWindow(config, isPrivate: false, session: $0) }
        first.window.makeKeyAndOrderFront(nil)
        return first
    }

    private func saveSessionSoon() {
        guard sessionSave == nil else { return }
        let work = DispatchWorkItem { [weak self] in self?.saveSession() }
        sessionSave = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2, execute: work)
    }

    private func saveSession() {
        sessionSave?.cancel()
        sessionSave = nil
        Session(windows: browsers.compactMap(\.session)).map { Library.save($0, to: Self.sessionFile) }
    }

    @discardableResult
    private func openWindow(_ config: Config, isPrivate: Bool, session: Session? = nil, showsGuide: Bool = false) -> BrowserController {
        let browser = BrowserController(
            modules: isPrivate ? modules.filter { !($0 is ExtensionsModule) } : modules,
            config: config,
            library: library,
            isPrivate: isPrivate,
            session: session,
            showsGuide: showsGuide
        )
        browser.onReloadConfig = { [weak self, unowned browser] in
            guard let self else { return }
            browser.configReloaded(reloadConfig())
        }
        browser.onChangeSetting = { [weak self] in self?.sync.syncSoon() }
        browser.onNewWindow = { [weak self] isPrivate in
            guard let self else { return }
            openWindow(loadConfig(), isPrivate: isPrivate)
        }
        browser.onClearHistory = { [weak self] in
            guard let self else { return }
            library.clearHistory(at: Date())
            browsers.forEach { $0.forgetClosedPages() }
            saveSession()
        }
        browser.onSessionChange = { [weak self] in self?.saveSessionSoon() }
        browser.onClose = { [weak self, unowned browser] in
            guard let self, browsers.count > 1 else { return }
            saveSession()
            browsers.removeAll { $0 === browser }
            saveSession()
        }
        if let front = self.browser {
            browser.window.setFrameTopLeftPoint(front.window.cascadeTopLeft(from: NSPoint(x: front.window.frame.minX, y: front.window.frame.maxY)))
        }
        browsers.append(browser)
        browser.window.makeKeyAndOrderFront(nil)
        return browser
    }

    private func loadConfig() -> Config {
        let folder = ConfigFile.url.deletingLastPathComponent()
        let config = Config(text: (try? String(contentsOf: ConfigFile.url, encoding: .utf8)) ?? "") { path in
            let file = path.hasPrefix("/") ? URL(fileURLWithPath: path) : folder.appending(path: path)
            return try? String(contentsOf: file, encoding: .utf8)
        }
        config.errors.forEach { NSLog("%@ %@", ConfigFile.url.path, $0.message(appLanguage)) }
        return config
    }

    @discardableResult
    private func reloadConfig() -> [ConfigError] {
        let config = loadConfig()
        menuActions = []
        NSApp.mainMenu = mainMenu(config.keyBindings)
        browsers.forEach { $0.apply(config) }
        listen(config)
        sync.syncSoon()
        return config.errors + Theme.problems
    }

    private func listen(_ config: Config) {
        remoteAccess = config.remoteAccess
        guard remoteAccess != .off else {
            remote = nil
            return
        }
        remote = remote ?? RemoteServer { [weak self] request in
            guard self?.remoteAccess.allows(request) == true else { return RemoteResponse(ok: false, output: Strings.onlyReads[appLanguage]) }
            let target = self?.browser.flatMap { $0.isPrivate ? nil : $0 } ?? self?.browsers.last { !$0.isPrivate }
            return await target?.answer(request) ?? RemoteResponse(ok: false, output: Strings.noWindowThatIsNotPrivate[appLanguage])
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        let target = browser.flatMap { $0.isPrivate ? nil : $0 } ?? browsers.last { !$0.isPrivate } ?? browser
        urls.forEach { target?.open($0) }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        let busy = browsers.filter { $0.downloads.running > 0 }
        guard let first = busy.first else { return .terminateNow }
        first.confirmLeavingDownloads(count: busy.map(\.downloads.running).reduce(0, +)) { leaving in
            if leaving { busy.forEach { $0.cancelDownloads() } }
            sender.reply(toApplicationShouldTerminate: leaving)
        }
        return .terminateLater
    }

    func applicationWillTerminate(_ notification: Notification) {
        library.saveHistory()
        saveSession()
        sync.syncBeforeQuitting()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    @objc private func openSupport(_ sender: Any?) {
        URL(string: Strings.supportAddress[appLanguage]).map { browser?.open($0) }
    }

    @objc private func runMenuItem(_ sender: NSMenuItem) {
        let action = menuActions[sender.tag]
        if [.back, .forward].contains(action), let editor = browser?.window.firstResponder as? NSTextView, let event = NSApp.currentEvent {
            editor.keyDown(with: event)
            return
        }
        if [.back, .forward].contains(action), let browser, let event = NSApp.currentEvent, event.type == .keyDown,
           let webView = browser.focusedPane?.webView, (browser.window.firstResponder as? NSView)?.isDescendant(of: webView) == true {
            webView.evaluateJavaScript(PageFocus.isTyping) { typing, _ in
                if typing as? Bool == true {
                    webView.keyDown(with: event)
                } else {
                    browser.run(action)
                }
            }
            return
        }
        browser?.run(action)
    }

    private func mainMenu(_ bindings: KeyBindings) -> NSMenu {
        let main = NSMenu()
        for section in MenuLayout.menus {
            let item = NSMenuItem()
            item.submenu = menu(section.title[appLanguage], section.entries, bindings)
            main.addItem(item)
            if section.title == Strings.windowMenu { NSApp.windowsMenu = item.submenu }
            if section.title == Strings.helpMenu { NSApp.helpMenu = item.submenu }
        }
        return main
    }

    private func menu(_ title: String, _ entries: [MenuEntry], _ bindings: KeyBindings) -> NSMenu {
        let menu = NSMenu(title: title)
        for entry in entries {
            switch entry {
            case .separator:
                menu.addItem(.separator())
            case .system(let id):
                guard let system = systemItems[id], let title = Strings.systemItems[id] else { continue }
                let item = menu.addItem(withTitle: title[appLanguage], action: system.action, keyEquivalent: system.key)
                item.keyEquivalentModifierMask = system.modifiers
                item.image = NSImage(systemSymbolName: system.symbol, accessibilityDescription: nil)
                if id == "support" { item.target = self }
                if id == "updates" { item.target = updater }
            case .submenu(let title, let symbol, let children):
                let item = menu.addItem(withTitle: title[appLanguage], action: nil, keyEquivalent: "")
                item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
                item.submenu = self.menu(title[appLanguage], children, bindings)
            case .command(let name, let symbol):
                guard let command = Command.all.first(where: { $0.name == name }) else { continue }
                let combos = bindings.bindings.filter { $0.action == command.action }.map(\.combo)
                let item = commandItem(command, combos.last, in: menu)
                item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
                for alternate in combos.dropLast() {
                    let hidden = commandItem(command, alternate, in: menu)
                    hidden.isHidden = true
                    hidden.allowsKeyEquivalentWhenHidden = true
                }
            }
        }
        return menu
    }

    private func commandItem(_ command: Command, _ combo: KeyCombo?, in menu: NSMenu) -> NSMenuItem {
        let keys = [
            "left": "\u{F702}", "right": "\u{F703}", "up": "\u{F700}", "down": "\u{F701}",
            "return": "\r", "tab": "\t", "plus": "+",
        ]
        let masks: [(KeyCombo.Modifiers, NSEvent.ModifierFlags)] = [
            (.command, .command), (.shift, .shift), (.option, .option), (.control, .control),
        ]
        let item = menu.addItem(
            withTitle: command.title[appLanguage],
            action: #selector(runMenuItem(_:)),
            keyEquivalent: combo.map { keys[$0.key] ?? $0.key } ?? ""
        )
        item.keyEquivalentModifierMask = NSEvent.ModifierFlags(
            masks.filter { combo?.modifiers.contains($0.0) == true }.map(\.1)
        )
        item.target = self
        item.tag = menuActions.count
        menuActions.append(command.action)
        return item
    }
}
