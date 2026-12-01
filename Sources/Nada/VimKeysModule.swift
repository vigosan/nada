import NadaCore
import WebKit

final class VimKeysModule: NSObject, BrowserModule, WKScriptMessageHandler {
    private var enabled = !UserDefaults.standard.bool(forKey: "vimkeys.disabled")
    private let controllers = NSHashTable<WKUserContentController>.weakObjects()
    private let script = WKUserScript(source: VimKeys.script, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: .defaultClient)
    private let openInPane: (URL, WKWebView) -> Void
    private let onHints: (String, WKWebView) -> Void

    init(openInPane: @escaping (URL, WKWebView) -> Void, onHints: @escaping (String, WKWebView) -> Void) {
        self.openInPane = openInPane
        self.onHints = onHints
    }

    var commands: [ModuleCommand] {
        []
    }

    var settings: [Setting] {
        [Setting(id: "vimkeys.enabled", title: Strings.vimKeys[appLanguage], value: Strings.vimKeysValue(enabled)[appLanguage])]
    }

    func configure(_ configuration: WKWebViewConfiguration) {
        let controller = configuration.userContentController
        guard !controllers.contains(controller) else { return }
        controllers.add(controller)
        controller.add(self, contentWorld: .defaultClient, name: VimKeys.openInPaneMessage)
        controller.add(self, contentWorld: .defaultClient, name: VimKeys.hintsMessage)
        if enabled { controller.addUserScript(script) }
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? String, let webView = message.webView else { return }
        if message.name == VimKeys.hintsMessage { return onHints(body, webView) }
        guard let url = URL(string: body) else { return }
        openInPane(url, webView)
    }

    func run(_ commandID: String) {}

    func changeSetting(_ settingID: String) {
        enabled.toggle()
        UserDefaults.standard.set(!enabled, forKey: "vimkeys.disabled")
        apply()
    }

    func preferencesChanged() {
        guard enabled == UserDefaults.standard.bool(forKey: "vimkeys.disabled") else { return }
        enabled.toggle()
        apply()
    }

    private func apply() {
        for controller in controllers.allObjects {
            controller.setUserScript(script, enabled: enabled)
        }
    }
}
