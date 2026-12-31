import AppKit
import NadaCore
import WebKit

enum ConfigFile {
    static let url = URL.homeDirectory.appending(path: ".config/nada/config")
}

final class BrowserController: NSObject, WKUIDelegate, NSWindowDelegate {
    let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 1200, height: 800),
        styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
        backing: .buffered,
        defer: false
    )
    private let strip = TabStripView()
    private let container = PanesView()
    private var responderObservation: NSKeyValueObservation?
    private let palette = PaletteView()
    private let noticeView = NoticeView()
    private let progressBar = NSView()
    private lazy var progressWidth = progressBar.widthAnchor.constraint(equalToConstant: 0)
    private var centeredPalette: [NSLayoutConstraint] = []
    private var cornerPalette: [NSLayoutConstraint] = []
    private var tabs = TabList<Tab>()
    private let modules: [BrowserModule]
    private var config: Config
    var onReloadConfig: () -> Void = {}
    var onChangeSetting: () -> Void = {}
    var onNewWindow: (Bool) -> Void = { _ in }
    var onClose: () -> Void = {}
    var onClearHistory: () -> Void = {}
    var onSessionChange: () -> Void = {}
    let isPrivate: Bool
    private let showsGuide: Bool
    private lazy var privateStore = WKWebsiteDataStore.nonPersistent()
    private var appearanceObservation: NSKeyValueObservation?
    private var mediaTimer: Timer?
    private var mediaTurn = 0
    private enum Mode: Equatable {
        case commands
        case settings(SettingsSection?)
        case saveBookmark
        case bookmarks(String?)
        case renameBookmarkCategory(String)
        case downloads(Int?)
        case permissions
        case configErrors([ConfigError])
        case find
    }

    private var mode = Mode.commands
    private var lastFind = ""
    private var closedPages: [URL] = []
    private var guide: Guide?
    private weak var guidePane: Pane?
    private var guideAxis = SplitAxis.horizontal
    private var guideHintsShown = false
    private var guideHintUsed = false
    private var guideShown = ""
    private weak var announcedPane: Pane?
    private var extensions: WKWebExtensionController? {
        modules.lazy.compactMap { ($0 as? ExtensionsModule)?.controller }.first
    }
    var downloads = DownloadList()
    var downloadFiles: [Int: URL] = [:]
    var activeDownloads: [ObjectIdentifier: (id: Int, download: WKDownload, observation: NSKeyValueObservation)] = [:]
    var trustedCertificates = TrustedCertificates()
    var shownQuestion: Question?
    var otherApps = OtherApps.installed
    private let library: Library
    private var searchEngine: SearchEngine {
        get { UserDefaults.standard.string(forKey: "search.engine").flatMap(SearchEngine.init) ?? .duckDuckGo }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "search.engine") }
    }
    private var settings: [Setting] {
        [
            Setting(id: "search.engine", title: Strings.searchEngine[appLanguage], value: searchEngine.title),
            Setting(id: "theme", title: Strings.theme[appLanguage], value: Theme.name),
        ] + modules.flatMap(\.settings)
    }

    init(modules: [BrowserModule], config: Config, library: Library = Library(), isPrivate: Bool = false, session: Session? = nil, showsGuide: Bool = false) {
        self.modules = modules
        self.config = config
        self.library = library
        self.isPrivate = isPrivate
        self.showsGuide = showsGuide
        super.init()
        modules.compactMap { $0 as? ExtensionsModule }.forEach { $0.browser = self }
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unifiedCompact
        window.titlebarSeparatorStyle = .none
        window.backgroundColor = Theme.window
        window.appearance = NSAppearance(named: Theme.colors.isDark ? .darkAqua : .aqua)
        window.center()
        window.isReleasedWhenClosed = false
        window.contentMinSize = NSSize(width: 400, height: 300)
        window.setFrameAutosaveName("Nada")
        strip.caption = isPrivate ? Strings.privateWindow[appLanguage] : ""
        window.delegate = self

        let root = NSView()
        root.wantsLayer = true
        window.contentView = root
        palette.isHidden = true
        palette.itemsForQuery = { [unowned self] query in
            switch mode {
            case .settings(let section):
                return Palette.settingsItems(query: query, settings: settings, bindings: config.keyBindings, section: section, language: appLanguage)
            case .find: return Palette.findItems(query: query, language: appLanguage)
            case .bookmarks(let category): return Palette.bookmarkItems(query: query, bookmarks: library.bookmarks, category: category, language: appLanguage)
            case .renameBookmarkCategory(let category): return Palette.bookmarkRenameItems(query: query, category: category, language: appLanguage)
            case .configErrors(let errors): return Palette.configErrorItems(query: query, errors: errors, language: appLanguage)
            case .permissions: return Palette.permissionItems(query: query, permissions: library.permissions, language: appLanguage)
            case .downloads(let selected): return Palette.downloadItems(query: query, downloads: downloads, selected: selected, language: appLanguage)
            case .saveBookmark:
                guard let page = tabs.active?.focused?.webView.url else { return [] }
                return Palette.bookmarkSaveItems(query: query, bookmarks: library.bookmarks, page: page, language: appLanguage)
            case .commands: break
            }
            return Palette.items(
                query: query,
                tabTitles: tabs.tabs.map(\.title),
                activeTab: tabs.activeIndex,
                moduleCommands: self.modules.flatMap(\.commands) + siteCommands + guideCommands,
                searchEngine: searchEngine,
                bindings: config.keyBindings,
                history: library.history,
                bookmarks: library.bookmarks,
                language: appLanguage
            )
        }
        palette.onClose = { [unowned self] in
            if case .settings(let section?) = mode {
                openPalette(mode: .settings(section.parent))
            } else if case .bookmarks(.some) = mode {
                openPalette(mode: .bookmarks(nil))
            } else if case .renameBookmarkCategory(let category) = mode {
                openPalette(mode: .bookmarks(category))
            } else if case .downloads(.some) = mode {
                openPalette(mode: .downloads(nil))
            } else {
                closePalette()
            }
        }
        palette.onDismiss = { [unowned self] in
            palette.isHidden = true
            updateGuide()
        }
        container.onMoveDivider = { [weak self] in self?.moveDivider($0, to: $1) }
        strip.onSelect = { [unowned self] index in run(.selectTab(index)) }
        strip.onMore = { [unowned self] in openPalette() }
        palette.onRun = { [unowned self] action in
            if case .changeSetting(let id) = action {
                changeSetting(id)
                palette.reload()
                return
            }
            if case .find = action {
                run(action)
                return
            }
            if case .openSettingsSection(let section) = action {
                openPalette(mode: .settings(section))
                return
            }
            if case .openBookmarkCategory(let category) = action {
                openPalette(mode: .bookmarks(category))
                return
            }
            if case .download(let id) = action {
                openPalette(mode: .downloads(id))
                return
            }
            if case .editBookmarkCategory = action {
                run(action)
                return
            }
            if case .renameBookmarkCategory = action {
                run(action)
                return
            }
            closePalette()
            run(action)
        }
        progressBar.wantsLayer = true
        progressBar.layer?.backgroundColor = Theme.accent.cgColor
        for view in [strip, container, progressBar, palette, noticeView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            root.addSubview(view)
        }
        let titlebar = NSLayoutGuide()
        root.addLayoutGuide(titlebar)
        let content = window.contentLayoutGuide as! NSLayoutGuide
        NSLayoutConstraint.activate([
            titlebar.topAnchor.constraint(equalTo: root.topAnchor),
            titlebar.bottomAnchor.constraint(equalTo: content.topAnchor),
            strip.centerYAnchor.constraint(equalTo: titlebar.centerYAnchor),
            strip.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 78),
            strip.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -8),
            strip.heightAnchor.constraint(equalToConstant: 28),
            container.topAnchor.constraint(equalTo: content.topAnchor),
            container.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            container.trailingAnchor.constraint(equalTo: root.trailingAnchor),
            container.bottomAnchor.constraint(equalTo: root.bottomAnchor),
            progressBar.topAnchor.constraint(equalTo: container.topAnchor),
            progressBar.leadingAnchor.constraint(equalTo: root.leadingAnchor),
            progressBar.heightAnchor.constraint(equalToConstant: 2),
            progressWidth,
            noticeView.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            noticeView.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -24),
            noticeView.widthAnchor.constraint(lessThanOrEqualTo: root.widthAnchor, constant: -48),
        ])
        centeredPalette = [
            palette.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            palette.topAnchor.constraint(equalTo: root.topAnchor, constant: 120),
            Self.wideAsPossible(palette, 560),
            palette.leadingAnchor.constraint(greaterThanOrEqualTo: root.leadingAnchor, constant: 16),
        ]
        cornerPalette = [
            palette.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -16),
            palette.topAnchor.constraint(equalTo: content.topAnchor, constant: 12),
            Self.wideAsPossible(palette, 340),
            palette.leadingAnchor.constraint(greaterThanOrEqualTo: root.leadingAnchor, constant: 16),
        ]
        restore(session)
        extensions?.didOpenWindow(self)
        extensions?.didFocusWindow(self)
        responderObservation = window.observe(\.firstResponder) { [weak self] _, _ in self?.followClickedPane() }
        appearanceObservation = NSApp.observe(\.effectiveAppearance) { [weak self] _, _ in self?.applyTheme() }
        mediaTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.checkMedia() }
        mediaTimer?.tolerance = 0.5
    }

    private static func wideAsPossible(_ view: NSView, _ width: CGFloat) -> NSLayoutConstraint {
        let constraint = view.widthAnchor.constraint(equalToConstant: width)
        constraint.priority = .windowSizeStayPut - 10
        return constraint
    }

    func apply(_ config: Config) {
        self.config = config
        tabs.tabs.forEach { $0.layout.preservesZoom = config.preservesZoomOnNavigation }
        applyTheme()
    }

    private func applyTheme() {
        Theme.load(config)
        window.appearance = NSAppearance(named: Theme.colors.isDark ? .darkAqua : .aqua)
        window.backgroundColor = Theme.window
        progressBar.layer?.backgroundColor = Theme.accent.cgColor
        strip.restyle()
        container.restyle()
        palette.restyle()
        noticeView.restyle()
        for pane in tabs.tabs.flatMap(\.panes.values) {
            pane.view.layer?.backgroundColor = Theme.window.cgColor
            pane.dim.layer?.backgroundColor = Theme.veil.cgColor
        }
        refresh()
    }

    private func whenModulesReady(_ action: @escaping () -> Void) {
        var remaining = modules.count
        guard remaining > 0 else { return action() }
        for module in modules {
            module.whenReady {
                remaining -= 1
                if remaining == 0 { action() }
            }
        }
    }

    func open(_ url: URL) {
        if let pane = tabs.active?.focused, pane.isGuide {
            palette.isHidden = true
            return openInPane(url, from: pane.webView)
        }
        let blank = tabs.active?.focused.flatMap { $0.isBlank ? $0 : nil }
        load(url, in: blank ?? addTab(configuration: WKWebViewConfiguration()))
        palette.isHidden = true
        focusPage()
    }

    @discardableResult
    func openExtensionPage(_ url: URL?, configuration: WKWebViewConfiguration?) -> Pane {
        let pane = makePane(configuration: configuration ?? WKWebViewConfiguration(), extensionPage: configuration != nil)
        tabs.append(makeTab(pane))
        extensions?.didOpenTab(pane)
        showActiveTab()
        url.map { _ = pane.webView.load(URLRequest(url: $0)) }
        palette.isHidden = true
        focusPage()
        return pane
    }

    func leaveExtensionPage(_ pane: Pane, for request: URLRequest) {
        guard let tab = tabs.tabs.first(where: { $0.panes.values.contains { $0 === pane } }),
              let id = tab.panes.first(where: { $0.value === pane })?.key else { return }
        let replacement = makePane(configuration: WKWebViewConfiguration())
        extensions?.didCloseTab(pane, windowIsClosing: false)
        abandonQuestions(of: pane)
        tab.panes[id] = replacement
        extensions?.didOpenTab(replacement)
        showActiveTab()
        whenModulesReady { replacement.webView.load(request) }
    }

    func openInBackground(_ request: URLRequest) {
        let pane = makePane(configuration: WKWebViewConfiguration())
        tabs.insertAfterActive(makeTab(pane))
        extensions?.didOpenTab(pane)
        pane.webView.load(request)
        refresh()
    }

    func pane(for webView: WKWebView) -> Pane? {
        tabs.tabs.flatMap(\.panes.values).first { $0.webView === webView }
    }

    var panesInOrder: [Pane] {
        tabs.tabs.flatMap { tab in tab.panes.sorted { $0.key < $1.key }.map(\.value) }
    }

    var visiblePanes: [Pane] {
        tabs.active.map { Array($0.panes.values) } ?? []
    }

    var focusedPane: Pane? {
        tabs.active?.focused
    }

    var remoteTabs: [RemoteTab] {
        tabs.tabs.enumerated().map { index, tab in
            RemoteTab(index: index + 1, title: tab.title, url: tab.focused?.webView.url?.absoluteString ?? "", active: index == tabs.activeIndex)
        }
    }

    func rememberedCapture(_ site: String, _ device: CaptureDevice) -> PermissionDecision? {
        isPrivate ? nil : library.permissions.decision(for: site, device)
    }

    func rememberCapture(_ decision: PermissionDecision, _ site: String, _ device: CaptureDevice) {
        guard !isPrivate else { return }
        library.permissions.remember(decision, for: site, device)
        library.savePermissions()
    }

    func resolve(_ address: String) -> URL? {
        AddressResolver.url(for: address, searchEngine: searchEngine)
    }

    private var site: String? {
        isPrivate ? nil : SiteExceptions.site(of: focusedPane?.webView.url)
    }

    private var siteCommands: [ModuleCommand] {
        site.map { site in modules.flatMap { $0.commands(on: site) } } ?? []
    }

    func prepare(_ preferences: WKWebpagePreferences, for url: URL?) {
        modules.forEach { $0.prepare(preferences, for: url) }
    }

    func activate(_ pane: Pane) {
        guard let index = tabs.tabs.firstIndex(where: { $0.panes.values.contains { $0 === pane } }),
              let id = tabs.tabs[index].panes.first(where: { $0.value === pane })?.key else { return }
        tabs.select(index)
        tabs.tabs[index].layout.focus(id)
        showActiveTab()
    }

    func close(_ pane: Pane) {
        guard let index = tabs.tabs.firstIndex(where: { $0.panes.values.contains { $0 === pane } }) else { return }
        let previous = tabs.activeIndex ?? index
        let count = tabs.tabs.count
        activate(pane)
        close()
        guard previous != index else { return }
        tabs.select(tabs.tabs.count < count && previous > index ? previous - 1 : previous)
        showActiveTab()
    }

    func windowDidBecomeKey(_ notification: Notification) {
        modules.compactMap { $0 as? ExtensionsModule }.forEach { $0.browser = self }
        extensions?.didFocusWindow(self)
    }

    static let turnsBetweenFullChecks = 10

    func panesToCheck(turn: Int) -> [Pane] {
        let visible = visiblePanes
        return panesInOrder.filter { pane in
            pane.pending == nil && (turn % Self.turnsBetweenFullChecks == 0 || pane.hasMedia || visible.contains { $0 === pane })
        }
    }

    private func checkMedia() {
        mediaTurn += 1
        for pane in panesToCheck(turn: mediaTurn) {
            pane.webView.requestMediaPlaybackState { [weak self, weak pane] state in
                pane?.hasMedia = state != .none
                guard let pane, pane.isPlaying != (state == .playing) else { return }
                pane.isPlaying = state == .playing
                self?.refresh()
            }
        }
    }

    func windowWillClose(_ notification: Notification) {
        mediaTimer?.invalidate()
        panesInOrder.forEach(abandonQuestions)
        modules.compactMap { $0 as? ExtensionsModule }.forEach { $0.closed(self) }
        extensions?.didCloseWindow(self)
        onClose()
    }

    func forgetClosedPages() {
        closedPages = []
    }

    var session: Session? {
        guard config.restoresWindows, !isPrivate else { return nil }
        return Session(pages: tabs.tabs.map(\.sessionPage), active: tabs.activeIndex ?? 0, closed: closedPages)
    }

    private func restore(_ session: Session?) {
        closedPages = session?.closed ?? []
        for page in session?.tabs ?? [] {
            let pane = pendingPane(page)
            guard let split = page.split else {
                tabs.append(makeTab(pane))
                continue
            }
            let tab = Tab(layout: split.layout, panes: split.others.mapValues(pendingPane).merging([split.layout.focused: pane]) { $1 })
            tab.layout.preservesZoom = config.preservesZoomOnNavigation
            tabs.append(tab)
        }
        guard let session, !session.tabs.isEmpty else {
            if showsGuide {
                UserDefaults.standard.set(true, forKey: "guide.shown")
                return openGuide()
            }
            addTab(configuration: WKWebViewConfiguration())
            openPalette()
            return
        }
        tabs.select(session.active)
        showActiveTab()
    }

    private func pendingPane(_ page: SessionPage) -> Pane {
        let pane = makePane(configuration: WKWebViewConfiguration())
        pane.pending = page
        extensions?.didOpenTab(pane)
        return pane
    }

    func run(_ action: PaletteAction) {
        switch action {
        case .newWindow(let isPrivate):
            onNewWindow(isPrivate)
        case .open(let url):
            if let pane = tabs.active?.focused, pane.isGuide { return openInPane(url, from: pane.webView) }
            tabs.active?.focused.map { load(url, in: $0) }
            focusPage()
        case .newTab:
            addTab(configuration: WKWebViewConfiguration())
            openPalette()
        case .closeTab:
            close()
        case .reload:
            guard let pane = tabs.active?.focused else { return }
            if let failed = pane.failedURL {
                pane.webView.load(URLRequest(url: failed))
            } else {
                pane.webView.reload()
            }
        case .back:
            tabs.active?.focused?.webView.goBack()
        case .forward:
            tabs.active?.focused?.webView.goForward()
        case .toggleDevTools:
            toggleDevTools()
        case .selectTab(let index):
            tabs.select(index)
            showActiveTab()
        case .module(let id):
            if id == Self.skipGuide { return endGuide() }
            if let site, siteCommands.contains(where: { $0.id == id }) {
                let pages = panesInOrder.map(\.webView).filter { SiteExceptions.site(of: $0.url) == site }
                modules.first { $0.commands(on: site).contains { $0.id == id } }?.run(id, on: site, pages: pages)
                return
            }
            modules.first { $0.commands.contains { $0.id == id } }?.run(id)
        case .openSettings:
            openPalette(mode: .settings(nil))
        case .changeSetting(let id):
            changeSetting(id)
        case .togglePalette:
            if palette.isHidden {
                openPalette()
            } else {
                closePalette()
            }
        case .openLocation:
            openPalette(prefill: tabs.active?.focused.flatMap { $0.isGuide ? nil : $0.address?.absoluteString } ?? "")
        case .copyAddress:
            guard let address = tabs.active?.focused?.address else { return }
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(address.absoluteString, forType: .string)
            show(notice: Strings.addressCopied[appLanguage])
        case .split(let axis):
            split(axis)
        case .focusPane(let direction):
            tabs.active?.layout.moveFocus(direction)
            showActiveTab()
        case .cyclePane(let forward):
            if forward {
                tabs.active?.layout.focusNext()
            } else {
                tabs.active?.layout.focusPrevious()
            }
            showActiveTab()
        case .resizePane(let direction):
            tabs.active?.layout.resize(direction)
            showActiveTab()
        case .zoomPane:
            tabs.active?.layout.toggleZoom()
            showActiveTab()
        case .toggleFullscreen:
            window.toggleFullScreen(nil)
        case .cycleWindowSize:
            guard !window.styleMask.contains(.fullScreen), let screen = window.screen else { return }
            window.setFrame(WindowSize.next(after: window.frame, in: screen.visibleFrame), display: true, animate: !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)
        case .nextTab:
            tabs.selectNext()
            showActiveTab()
        case .previousTab:
            tabs.selectPrevious()
            showActiveTab()
        case .moveTab(let forward):
            guard let previous = tabs.moveActive(by: forward ? 1 : -1) else { return }
            tabs.active?.focused.map { extensions?.didMoveTab($0, from: previous, in: self) }
            showActiveTab()
        case .duplicateTab:
            guard let address = tabs.active?.focused?.address else { return }
            let pane = makePane(configuration: WKWebViewConfiguration())
            tabs.insertAfterActive(makeTab(pane))
            tabs.selectNext()
            extensions?.didOpenTab(pane)
            pane.webView.load(URLRequest(url: address))
            showActiveTab()
        case .equalizePanes:
            tabs.active?.layout.equalize()
            showActiveTab()
        case .reopenTab:
            guard let url = closedPages.popLast() else { return show(notice: Strings.noClosedTabs[appLanguage]) }
            addTab(configuration: WKWebViewConfiguration()).webView.load(URLRequest(url: url))
        case .zoomIn:
            zoomPage { $0 * 1.1 }
        case .zoomOut:
            zoomPage { $0 / 1.1 }
        case .resetZoom:
            zoomPage { _ in 1 }
        case .startFind:
            openPalette(prefill: lastFind, mode: .find)
        case .findNext:
            run(lastFind.isEmpty ? .startFind : .find(lastFind, backwards: false))
        case .findPrevious:
            run(lastFind.isEmpty ? .startFind : .find(lastFind, backwards: true))
        case .editKeyBindings:
            if !FileManager.default.fileExists(atPath: ConfigFile.url.path) {
                try? FileManager.default.createDirectory(at: ConfigFile.url.deletingLastPathComponent(), withIntermediateDirectories: true)
                try? Config.template(appLanguage).write(to: ConfigFile.url, atomically: true, encoding: .utf8)
            }
            NSWorkspace.shared.open(ConfigFile.url)
        case .openSettingsSection(let section):
            openPalette(mode: .settings(section))
        case .bookmarkPage:
            guard tabs.active?.focused?.isBlank == false else { return }
            openPalette(mode: .saveBookmark)
        case .openBookmarks:
            openPalette(mode: .bookmarks(nil))
        case .openBookmarkCategory(let category):
            openPalette(mode: .bookmarks(category))
        case .editBookmarkCategory(let category):
            openPalette(prefill: Bookmarks.displayName(of: category, appLanguage), mode: .renameBookmarkCategory(category))
        case .renameBookmarkCategory(let category, let name):
            library.bookmarks.rename(category: category, to: name)
            library.saveBookmarks()
            openPalette(mode: .bookmarks(name))
        case .saveBookmark(let category):
            guard let pane = tabs.active?.focused, let url = pane.webView.url else { return }
            library.bookmarks.save(url: url, title: pane.title, category: category)
            library.saveBookmarks()
        case .removeBookmark:
            guard let url = tabs.active?.focused?.webView.url else { return }
            library.bookmarks.remove(url: url)
            library.saveBookmarks()
        case .openDownloads:
            openPalette(mode: .downloads(nil))
        case .download(let id):
            openPalette(mode: .downloads(id))
        case .openDownloadedFile(let id):
            downloadFiles[id].map { _ = NSWorkspace.shared.open($0) }
        case .revealDownload(let id):
            downloadFiles[id].map { NSWorkspace.shared.activateFileViewerSelecting([$0]) }
        case .cancelDownload(let id):
            cancelDownload(id)
        case .openGuide:
            openGuide()
        case .openPermissions:
            openPalette(mode: .permissions)
        case .forgetPermission(let origin, let device):
            library.permissions.forget(origin, device)
            library.savePermissions()
            openPalette(mode: .permissions)
        case .clearDownloads:
            downloads.clear()
            downloadFiles = downloadFiles.filter { id, _ in downloads.items.contains { $0.id == id } }
        case .reloadConfig:
            onReloadConfig()
        case .clearHistory:
            ask(
                Strings.clearHistoryQuestion[appLanguage],
                detail: Strings.clearHistoryDetail[appLanguage],
                buttons: [Strings.clear[appLanguage], Strings.cancel[appLanguage]]
            ) { [weak self] response in
                guard response == .alertFirstButtonReturn else { return }
                self?.onClearHistory()
            }
        case .makeDefaultBrowser:
            NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpenURLsWithScheme: "http") { [weak self] error in
                guard let error else { return }
                DispatchQueue.main.async {
                    self?.ask(
                        Strings.couldNotChangeDefaultBrowser[appLanguage],
                        detail: error.localizedDescription,
                        buttons: [Strings.ok[appLanguage]]
                    ) { _ in }
                }
            }
        case .printPage:
            guard let webView = tabs.active?.focused?.webView else { return }
            let operation = webView.printOperation(with: NSPrintInfo.shared)
            operation.view?.frame = webView.bounds
            operation.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
        case .pauseMedia:
            panesInOrder.forEach { $0.webView.pauseAllMediaPlayback() }
        case .toggleReader:
            let colors = Theme.colors
            let script = Reader.toggle(
                background: colors.background.hex,
                foreground: colors.foreground.hex,
                accent: colors.accent.hex,
                fontFamily: Theme.fontFamily,
                notice: Strings.notAnArticle[appLanguage]
            )
            tabs.active?.focused?.webView.evaluateJavaScript(script, in: nil, in: .defaultClient)
        case .fillVideo:
            tabs.active?.focused?.webView.evaluateJavaScript(VideoFill.toggle, completionHandler: videoAnswered)
        case .pictureInPicture:
            tabs.active?.focused?.webView.evaluateJavaScript(PictureInPicture.toggle, completionHandler: videoAnswered)
        case .playbackSpeed(let faster):
            tabs.active?.focused?.webView.evaluateJavaScript(PlaybackSpeed.change(by: faster ? 0.25 : -0.25), completionHandler: videoAnswered)
        case .clearSiteData:
            ask(
                Strings.clearSiteDataQuestion[appLanguage],
                detail: Strings.clearSiteDataDetail[appLanguage],
                buttons: [Strings.clear[appLanguage], Strings.cancel[appLanguage]]
            ) { response in
                guard response == .alertFirstButtonReturn else { return }
                WKWebsiteDataStore.default().removeData(
                    ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
                    modifiedSince: .distantPast
                ) {}
            }
        case .find(let text, let backwards):
            lastFind = text
            let configuration = WKFindConfiguration()
            configuration.backwards = backwards
            tabs.active?.focused?.webView.find(text, configuration: configuration) { [weak self] result in
                if !result.matchFound { self?.show(notice: Strings.notFound(text)[appLanguage]) }
            }
        }
    }

    var notice: String? {
        noticeView.text
    }

    var paletteItems: [String] {
        palette.isHidden ? [] : palette.items.map(\.title)
    }

    func show(notice: String, for seconds: TimeInterval = 2) {
        noticeView.show(notice, for: seconds)
    }

    func configReloaded(_ errors: [ConfigError]) {
        guard errors.isEmpty else {
            noticeView.hide()
            return openPalette(mode: .configErrors(errors))
        }
        show(notice: Strings.configReloaded[appLanguage])
    }

    private func videoAnswered(_ answer: Any?, _ error: Error?) {
        if answer as? String == "none" { show(notice: Strings.noVideo[appLanguage]) }
    }

    func windowWillEnterFullScreen(_ notification: Notification) {
        strip.isHidden = true
    }

    func windowWillExitFullScreen(_ notification: Notification) {
        strip.isHidden = false
    }

    private func changeSetting(_ id: String) {
        if id == "search.engine" {
            searchEngine = searchEngine.next
        } else if id == "theme" {
            run(.editKeyBindings)
        } else {
            modules.first { $0.settings.contains { $0.id == id } }?.changeSetting(id)
        }
        onChangeSetting()
    }

    private func openPalette(prefill: String = "", mode: Mode = .commands) {
        self.mode = mode
        NSLayoutConstraint.deactivate(mode == .find ? centeredPalette : cornerPalette)
        NSLayoutConstraint.activate(mode == .find ? cornerPalette : centeredPalette)
        let placeholder = switch mode {
        case .commands: Strings.palettePlaceholder[appLanguage]
        case .find: Strings.findInPage[appLanguage]
        case .settings(let section): section?.path(appLanguage) ?? Strings.settings[appLanguage]
        case .saveBookmark: Strings.saveBookmarkPlaceholder[appLanguage]
        case .bookmarks(let category):
            category.map { Strings.path(Strings.bookmarks, Text(Bookmarks.displayName(of: $0, appLanguage)))[appLanguage] }
                ?? Strings.bookmarks[appLanguage]
        case .renameBookmarkCategory(let category):
            Strings.renamePlaceholder(Bookmarks.displayName(of: category, appLanguage))[appLanguage]
        case .configErrors: Strings.configErrors[appLanguage]
        case .permissions:
            (library.permissions.all.isEmpty ? Strings.noSavedPermissions : Strings.sitePermissions)[appLanguage]
        case .downloads(let selected):
            downloads.items.first { $0.id == selected }.map { Strings.path(Strings.downloads, Text($0.name))[appLanguage] }
                ?? (downloads.items.isEmpty ? Strings.noDownloads : Strings.downloads)[appLanguage]
        }
        palette.open(prefill: prefill, placeholder: placeholder)
        updateGuide()
    }

    private func zoomPage(_ change: (Double) -> Double) {
        guard let webView = tabs.active?.focused?.webView else { return }
        webView.pageZoom = min(3, max(0.5, change(webView.pageZoom)))
        guard !isPrivate else { return }
        library.zoom.set(webView.pageZoom, for: webView.url)
        library.saveZoom()
    }

    func restoreZoom(of webView: WKWebView) {
        webView.pageZoom = library.zoom.factor(for: webView.url)
    }

    func openInPane(_ url: URL, from webView: WKWebView) {
        guard let tab = tabs.active, tab.focused?.webView === webView else { return }
        guard let axis = [SplitAxis.horizontal, .vertical].first(where: { hasRoom(for: $0, in: tab) }) else {
            load(url, in: addTab(configuration: WKWebViewConfiguration()))
            return show(notice: Strings.noRoomForPane[appLanguage])
        }
        let pane = makePane(configuration: WKWebViewConfiguration())
        tab.panes[tab.layout.split(axis)] = pane
        extensions?.didOpenTab(pane)
        showActiveTab()
        load(url, in: pane)
        focusPage()
    }

    private func hasRoom(for axis: SplitAxis, in tab: Tab) -> Bool {
        window.contentView?.layoutSubtreeIfNeeded()
        return tab.layout.canSplit(axis, in: container.bounds.size)
    }

    private func moveDivider(_ divider: PaneDivider, to point: CGPoint) {
        tabs.active?.layout.move(divider, to: point)
        showActiveTab()
    }

    private func split(_ axis: SplitAxis) {
        guard let tab = tabs.active else { return }
        guard hasRoom(for: axis, in: tab) else { return show(notice: Strings.noRoomForPane[appLanguage]) }
        let pane = makePane(configuration: WKWebViewConfiguration())
        tab.panes[tab.layout.split(axis)] = pane
        extensions?.didOpenTab(pane)
        showActiveTab()
        openPalette()
    }

    private func close() {
        guard let tab = tabs.active else { return }
        let closing = tab.layout.focused
        tab.focused.flatMap { $0.isGuide ? nil : $0.address }.map { closedPages.append($0) }
        tab.focused.map { extensions?.didCloseTab($0, windowIsClosing: false) }
        tab.focused.map(abandonQuestions)
        if tab.layout.closeFocused() {
            tab.panes.removeValue(forKey: closing)
        } else {
            _ = tabs.closeActive()
            if tabs.active == nil { return window.close() }
        }
        showActiveTab()
    }

    private func toggleDevTools() {
        let accessor = Selector(("_inspector"))
        guard let webView = tabs.active?.focused?.webView, webView.responds(to: accessor),
              let inspector = webView.perform(accessor)?.takeUnretainedValue() as? NSObject,
              inspector.responds(to: Selector(("isVisible"))) else { return }
        let visible = inspector.value(forKey: "isVisible") as? Bool ?? false
        let change = Selector((visible ? "close" : "show"))
        if inspector.responds(to: change) { inspector.perform(change) }
    }

    private func followClickedPane() {
        guard let tab = tabs.active, let responder = window.firstResponder as? NSView,
              let clicked = tab.panes.first(where: { responder.isDescendant(of: $0.value.webView) })?.key,
              clicked != tab.layout.focused else { return }
        tab.layout.focus(clicked)
        refresh()
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        addTab(configuration: configuration).webView
    }

    func webViewDidClose(_ webView: WKWebView) {
        pane(for: webView).map(close)
    }

    @discardableResult
    private func addTab(configuration: WKWebViewConfiguration) -> Pane {
        let pane = makePane(configuration: configuration)
        tabs.append(makeTab(pane))
        extensions?.didOpenTab(pane)
        showActiveTab()
        return pane
    }

    private func makeTab(_ pane: Pane) -> Tab {
        let tab = Tab(pane: pane)
        tab.layout.preservesZoom = config.preservesZoomOnNavigation
        return tab
    }

    private func makePane(configuration: WKWebViewConfiguration, extensionPage: Bool = false) -> Pane {
        if !extensionPage { modules.forEach { $0.configure(configuration) } }
        if isPrivate { configuration.websiteDataStore = privateStore }
        let pane = Pane(configuration: configuration, extensionPage: extensionPage)
        pane.browser = self
        pane.webView.uiDelegate = self
        pane.webView.navigationDelegate = self
        pane.observations = [
            pane.webView.observe(\.title) { [weak self, weak pane] _, _ in
                pane.map { self?.record($0) }
                pane.map { self?.extensions?.didChangeTabProperties(.title, for: $0) }
                self?.refresh()
            },
            pane.webView.observe(\.url) { [weak self, weak pane] _, _ in
                pane.map { self?.extensions?.didChangeTabProperties(.URL, for: $0) }
                self?.onSessionChange()
                self?.refresh()
            },
            pane.webView.observe(\.estimatedProgress) { [weak self] _, _ in self?.refresh() },
            pane.webView.observe(\.isLoading) { [weak self, weak pane] _, _ in
                pane.map { self?.extensions?.didChangeTabProperties(.loading, for: $0) }
                self?.refresh()
            },
        ]
        return pane
    }

    private func record(_ pane: Pane) {
        guard !isPrivate, let url = pane.webView.url, ["http", "https"].contains(url.scheme),
              let title = pane.webView.title, !title.isEmpty else { return }
        library.recordVisit(url: url, title: title, at: Date(), newVisit: pane.recordedURL != url)
        pane.recordedURL = url
    }

    private func load(_ url: URL, in pane: Pane) {
        pane.pending = SessionPage(url: url, title: url.host() ?? url.absoluteString)
        loadPending(pane)
        refresh()
    }

    private func loadPending(_ pane: Pane) {
        guard pane.pending != nil else { return }
        whenModulesReady { [weak pane] in
            guard let pane, let page = pane.pending else { return }
            pane.pending = nil
            if let state = page.state {
                pane.webView.interactionState = state
            } else {
                pane.webView.load(URLRequest(url: page.url))
            }
        }
    }

    private func showActiveTab() {
        let tab = tabs.active
        for pane in tab?.panes.values ?? [:].values {
            loadPending(pane)
        }
        container.show(tab?.layout.frames.compactMap { id, frame in
            tab?.panes[id].map { (view: $0.view, frame: frame) }
        } ?? [], dividers: tab?.layout.dividers ?? [])
        questionsChanged()
        onSessionChange()
        if palette.isHidden { focusPage() }
    }

    func questionsChanged() {
        showQuestion()
        refresh()
    }

    private func refresh() {
        let items = tabs.tabs.enumerated().map { index, tab in
            TabStripView.Item(
                title: TabLabel.text(title: tab.title, address: tab.focused?.address, active: index == tabs.activeIndex, playing: tab.isPlaying, waiting: tab.isWaiting),
                detail: tab.focused?.address?.absoluteString ?? ""
            )
        }
        strip.update(tabs: items, active: tabs.activeIndex)
        if let tab = tabs.active {
            for (id, pane) in tab.panes {
                pane.webView.isHidden = pane.isBlank
                let focused = id == tab.layout.focused
                pane.dim.isHidden = tab.panes.count == 1 || focused
                pane.view.layer?.borderColor = Theme.accent.withAlphaComponent(0.5).cgColor
                pane.view.layer?.borderWidth = tab.panes.count > 1 && focused ? 1 : 0
            }
        }
        refreshProgress()
        if let pane = focusedPane, pane !== announcedPane {
            extensions?.didActivateTab(pane, previousActiveTab: announcedPane)
            announcedPane = pane
        }
        updateGuide()
    }

    func downloadsChanged() {
        refreshProgress()
        if !palette.isHidden, case .downloads = mode { palette.reload() }
    }

    func refreshProgress() {
        let webView = tabs.active?.focused?.webView
        let loading = webView?.isLoading == true ? webView?.estimatedProgress : nil
        let progress = loading ?? downloads.progress.map { max(0.03, $0) }
        progressBar.isHidden = progress == nil
        progressWidth.constant = container.bounds.width * (progress ?? 0)
    }

    private func closePalette() {
        palette.isHidden = true
        focusPage()
        updateGuide()
    }

    private func focusPage() {
        window.makeFirstResponder(tabs.active?.focused.flatMap { $0.isBlank ? nil : $0.webView })
    }
}

extension BrowserController {
    private static let skipGuide = "guide.skip"

    private var guideCommands: [ModuleCommand] {
        guide == nil ? [] : [ModuleCommand(id: Self.skipGuide, title: Strings.skipGuide[appLanguage])]
    }

    private var guideKeys: [GuideKey] {
        Guide.keys(bindings: config.keyBindings, vimKeys: !UserDefaults.standard.bool(forKey: "vimkeys.disabled"), split: guideAxis)
    }

    private func tab(of pane: Pane) -> Tab? {
        tabs.tabs.first { $0.panes.values.contains { $0 === pane } }
    }

    private func openGuide() {
        if guide != nil, let pane = guidePane { return activate(pane) }
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(GuideMessages(browser: self), name: GuidePage.message)
        let pane = addTab(configuration: configuration)
        pane.isGuide = true
        guidePane = pane
        guideAxis = .horizontal
        guideHintsShown = false
        guideHintUsed = false
        guide = Guide(steps: guideKeys.map(\.step))
        loadGuidePage()
        palette.isHidden = true
        showActiveTab()
    }

    private func loadGuidePage() {
        guard let pane = guidePane else { return }
        guideShown = ""
        let colors = Theme.colors
        let html = GuidePage.html(
            keys: guideKeys,
            language: appLanguage,
            background: colors.background.hex,
            foreground: colors.foreground.hex,
            accent: colors.accent.hex,
            importFrom: ImportSource.available(home: .homeDirectory) { FileManager.default.fileExists(atPath: $0.path) }
                .first { $0 != .safari }?.name ?? ImportSource.safari.name
        )
        pane.webView.loadHTMLString(html, baseURL: nil)
    }

    private func updateGuide() {
        guard var guide else { return }
        guard let pane = guidePane, let tab = tab(of: pane) else { return endGuide() }
        let others = tab.panes.filter { $0.value !== pane }
        if let guideID = tab.panes.first(where: { $0.value === pane })?.key, let other = others.first?.key,
           let mine = tab.layout.frames[guideID], let theirs = tab.layout.frames[other] {
            let axis: SplitAxis = abs(theirs.minX - mine.minX) >= abs(theirs.minY - mine.minY) ? .horizontal : .vertical
            if axis != guideAxis {
                guideAxis = axis
                loadGuidePage()
            }
        }
        let focused = tab.focused === pane
        let before = guide.step
        guide.observe(GuideFacts(
            paletteOpen: !palette.isHidden && tabs.active === tab,
            paneCount: tab.panes.count,
            practiceHasPage: others.values.contains { !$0.isBlank || $0.webView.isLoading },
            hintsShown: guideHintsShown,
            hintUsed: guideHintUsed,
            guideFocused: focused
        ))
        guideHintUsed = false
        self.guide = guide
        if guide.step == .hint, before != .hint {
            others.values.forEach { $0.webView.evaluateJavaScript("document.activeElement?.blur()") }
        }
        let script = GuidePage.show(guide.step, hintsShown: guide.hintsShown, guideFocused: focused && palette.isHidden)
        guard script != guideShown else { return }
        guideShown = script
        pane.webView.evaluateJavaScript(script)
    }

    func guideDidLoad(_ webView: WKWebView) {
        guard let guide, let pane = pane(for: webView), let guidePane, tab(of: pane) === tab(of: guidePane) else { return }
        if pane.isGuide {
            guideShown = ""
        } else if guide.step == .hint {
            webView.evaluateJavaScript("document.activeElement?.blur()")
        }
        updateGuide()
    }

    func hintsChanged(_ what: String, in webView: WKWebView) {
        guard guide != nil, let pane = pane(for: webView), !pane.isGuide else { return }
        guideHintsShown = what == "shown"
        if what == "used" { guideHintUsed = true }
        updateGuide()
    }

    func endGuide() {
        guard guide != nil else { return }
        guide = nil
        let pane = guidePane
        guidePane = nil
        let tab = pane.flatMap(tab(of:)) ?? tabs.active
        for other in tab?.panes.values ?? [:].values where other !== pane {
            other.webView.evaluateJavaScript(VimKeys.hideHints, in: nil, in: .defaultClient)
        }
        if let pane, tab?.panes.values.contains(where: { $0 === pane }) == true { close(pane) }
        if tabs.active?.focused?.isBlank == true { openPalette() }
    }
}

final class GuideMessages: NSObject, WKScriptMessageHandler {
    private weak var browser: BrowserController?

    init(browser: BrowserController) {
        self.browser = browser
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.body as? String == "skip" else { return }
        browser?.endGuide()
    }
}
