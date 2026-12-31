import AppKit
import NadaCore
import WebKit

final class DimView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }
}

extension WKPreferences {
    func enablePrivate(_ key: String) {
        let setter = key.prefix(1).uppercased() + key.dropFirst() + ":"
        guard ["set", "_set"].contains(where: { responds(to: Selector($0 + setter)) }) else {
            return NSLog("WebKit ya no tiene la preferencia %@", key)
        }
        setValue(true, forKey: key)
    }
}

private let browserName = BrowserIdentity.name(
    safari: NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Safari")
        .flatMap(Bundle.init(url:))?.infoDictionary?["CFBundleShortVersionString"] as? String
)

final class Pane: NSObject {
    weak var browser: BrowserController?
    let view = NSView()
    let dim = DimView()
    let webView: WKWebView
    var observations: [NSKeyValueObservation] = []
    var recordedURL: URL?
    var failedURL: URL?
    var pending: SessionPage?
    var isPlaying = false
    var hasMedia = false
    var hasEdits = false
    var isClosing = false
    var isAskedToLeave = false
    var isSilent = false
    var answerAboutLeaving: ((Bool) -> Void)?
    var replyToPage: (@MainActor @Sendable (Bool) -> Void)?
    var lastSeen = ProcessInfo.processInfo.systemUptime
    var isGuide = false
    var questions: [Question] = []
    var hasAsked = false
    var isSilenced = false
    var refusedSchemes: Set<String> = []

    init(configuration: WKWebViewConfiguration, extensionPage: Bool = false) {
        configuration.preferences.enablePrivate("developerExtrasEnabled")
        configuration.preferences.isElementFullscreenEnabled = true
        configuration.preferences.enablePrivate("allowsPictureInPictureMediaPlayback")
        if !extensionPage { configuration.preferences.javaScriptCanOpenWindowsAutomatically = false }
        if !extensionPage { configuration.applicationNameForUserAgent = browserName }
        webView = WKWebView(frame: view.bounds, configuration: configuration)
        super.init()
        webView.isInspectable = true
        webView.allowsBackForwardNavigationGestures = true
        webView.autoresizingMask = [.width, .height]
        view.wantsLayer = true
        view.layer?.backgroundColor = Theme.window.cgColor
        view.addSubview(webView)
        dim.frame = view.bounds
        dim.autoresizingMask = [.width, .height]
        dim.wantsLayer = true
        dim.layer?.backgroundColor = Theme.veil.cgColor
        view.addSubview(dim)
    }

    var isBlank: Bool {
        webView.url == nil && pending == nil && !isGuide
    }

    var address: URL? {
        failedURL ?? pending?.url ?? webView.url
    }

    var navigationState: Data? {
        if let pending { return pending.state }
        return failedURL == nil ? webView.interactionState as? Data : nil
    }

    var sessionPage: SessionPage? {
        isGuide ? nil : address.map { SessionPage(url: $0, title: title, state: navigationState) }
    }

    var title: String {
        if let title = webView.title, !title.isEmpty { return title }
        return pending?.title ?? webView.url?.host() ?? Strings.newTab[appLanguage]
    }
}

final class Tab {
    var layout = PaneLayout()
    var panes: [Int: Pane]

    init(pane: Pane) {
        panes = [layout.focused: pane]
    }

    init(layout: PaneLayout, panes: [Int: Pane]) {
        self.layout = layout
        self.panes = panes
    }

    var sessionPage: SessionPage? {
        SessionPage(layout: layout, pages: panes.compactMapValues(\.sessionPage))
    }

    var focused: Pane? {
        panes[layout.focused]
    }

    var title: String {
        focused?.title ?? ""
    }

    var isWaiting: Bool {
        panes.values.contains { !$0.questions.isEmpty }
    }

    var isPlaying: Bool {
        panes.values.contains(where: \.isPlaying)
    }
}
