import NadaCore
import WebKit

final class GuideTour {
    static let skip = "guide.skip"

    private unowned let browser: BrowserController
    private var guide: Guide?
    private weak var pane: Pane?
    private var axis = SplitAxis.horizontal
    private var hintsShown = false
    private var hintUsed = false
    private var shown = ""

    init(browser: BrowserController) {
        self.browser = browser
    }

    var commands: [ModuleCommand] {
        guide == nil ? [] : [ModuleCommand(id: Self.skip, title: Strings.skipGuide[appLanguage])]
    }

    private var keys: [GuideKey] {
        Guide.keys(bindings: browser.config.keyBindings, vimKeys: !UserDefaults.standard.bool(forKey: "vimkeys.disabled"), split: axis)
    }

    private func tab(of pane: Pane) -> Tab? {
        browser.tabs.tabs.first { $0.panes.values.contains { $0 === pane } }
    }

    func start() {
        if guide != nil, let pane { return browser.activate(pane) }
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.add(GuideMessages(tour: self), name: GuidePage.message)
        let pane = browser.addTab(configuration: configuration)
        pane.isGuide = true
        self.pane = pane
        axis = .horizontal
        hintsShown = false
        hintUsed = false
        guide = Guide(steps: keys.map(\.step))
        loadPage()
        browser.palette.isHidden = true
        browser.showActiveTab()
    }

    private func loadPage() {
        guard let pane else { return }
        shown = ""
        let colors = Theme.colors
        let html = GuidePage.html(
            keys: keys,
            language: appLanguage,
            background: colors.background.hex,
            foreground: colors.foreground.hex,
            accent: colors.accent.hex,
            importFrom: ImportSource.available(home: .homeDirectory) { FileManager.default.fileExists(atPath: $0.path) }
                .first { $0 != .safari }?.name ?? ImportSource.safari.name
        )
        pane.webView.loadHTMLString(html, baseURL: nil)
    }

    func update() {
        guard var guide else { return }
        guard let pane, let tab = tab(of: pane) else { return end() }
        let others = tab.panes.filter { $0.value !== pane }
        if let guideID = tab.panes.first(where: { $0.value === pane })?.key, let other = others.first?.key,
           let mine = tab.layout.frames[guideID], let theirs = tab.layout.frames[other] {
            let current: SplitAxis = abs(theirs.minX - mine.minX) >= abs(theirs.minY - mine.minY) ? .horizontal : .vertical
            if current != axis {
                axis = current
                loadPage()
            }
        }
        let focused = tab.focused === pane
        let before = guide.step
        guide.observe(GuideFacts(
            paletteOpen: !browser.palette.isHidden && browser.tabs.active === tab,
            paneCount: tab.panes.count,
            practiceHasPage: others.values.contains { !$0.isBlank || $0.webView.isLoading },
            hintsShown: hintsShown,
            hintUsed: hintUsed,
            guideFocused: focused
        ))
        hintUsed = false
        self.guide = guide
        if guide.step == .hint, before != .hint {
            others.values.forEach { $0.webView.evaluateJavaScript("document.activeElement?.blur()") }
        }
        let script = GuidePage.show(guide.step, hintsShown: guide.hintsShown, guideFocused: focused && browser.palette.isHidden)
        guard script != shown else { return }
        shown = script
        pane.webView.evaluateJavaScript(script)
    }

    func pageLoaded(_ webView: WKWebView) {
        guard let guide, let loaded = browser.pane(for: webView), let pane, tab(of: loaded) === tab(of: pane) else { return }
        if loaded.isGuide {
            shown = ""
        } else if guide.step == .hint {
            webView.evaluateJavaScript("document.activeElement?.blur()")
        }
        update()
    }

    func hintsChanged(_ what: String, in webView: WKWebView) {
        guard guide != nil, let pane = browser.pane(for: webView), !pane.isGuide else { return }
        hintsShown = what == "shown"
        if what == "used" { hintUsed = true }
        update()
    }

    func end() {
        guard guide != nil else { return }
        guide = nil
        let pane = pane
        self.pane = nil
        let tab = pane.flatMap(tab(of:)) ?? browser.tabs.active
        for other in tab?.panes.values ?? [:].values where other !== pane {
            other.webView.evaluateJavaScript(VimKeys.hideHints, in: nil, in: .defaultClient)
        }
        if let pane, tab?.panes.values.contains(where: { $0 === pane }) == true { browser.close(pane) }
        if browser.tabs.active?.focused?.isBlank == true { browser.openPalette() }
    }
}

private final class GuideMessages: NSObject, WKScriptMessageHandler {
    private weak var tour: GuideTour?

    init(tour: GuideTour) {
        self.tour = tour
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.body as? String == "skip" else { return }
        tour?.end()
    }
}
