import NadaCore
import WebKit

final class PageEditsModule: NSObject, BrowserModule, WKScriptMessageHandler {
    let commands: [ModuleCommand] = []
    let settings: [Setting] = []
    private let controllers = NSHashTable<WKUserContentController>.weakObjects()
    private let onEdit: (WKWebView) -> Void

    init(onEdit: @escaping (WKWebView) -> Void) {
        self.onEdit = onEdit
    }

    func configure(_ configuration: WKWebViewConfiguration) {
        let controller = configuration.userContentController
        guard !controllers.contains(controller) else { return }
        controllers.add(controller)
        controller.add(self, contentWorld: .defaultClient, name: PageEdits.message)
        controller.addUserScript(WKUserScript(source: PageEdits.script, injectionTime: .atDocumentStart, forMainFrameOnly: false, in: .defaultClient))
    }

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        message.webView.map(onEdit)
    }

    func run(_ commandID: String) {}

    func changeSetting(_ settingID: String) {}
}
