import AppKit
import NadaCore
import WebKit

extension BrowserController {
    private static let patience = 1.0

    func closeUnlessUnsaved() {
        guard let pane = focusedPane, !pane.isClosing, !canCloseNow(pane.webView) else { return close() }
        pane.isClosing = true
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.patience) { [weak self, weak pane] in
            guard let self, let pane, pane.isClosing, pane.questions.isEmpty else { return }
            close(pane)
        }
    }

    private func canCloseNow(_ webView: WKWebView) -> Bool {
        let selector = Selector(("_tryClose"))
        guard webView.responds(to: selector), let method = webView.method(for: selector) else { return true }
        typealias TryClose = @convention(c) (AnyObject, Selector) -> Bool
        return unsafeBitCast(method, to: TryClose.self)(webView, selector)
    }

    @objc(_webView:runBeforeUnloadConfirmPanelWithMessage:initiatedByFrame:completionHandler:)
    func confirmLeaving(_ webView: WKWebView, message: String, frame: WKFrameInfo, completionHandler: @escaping @MainActor @Sendable (Bool) -> Void) {
        ask(
            from: webView,
            Strings.unsavedChanges[appLanguage],
            detail: Strings.unsavedChangesDetail(frame.securityOrigin.host)[appLanguage],
            buttons: [Strings.leave[appLanguage], Strings.stay[appLanguage]]
        ) { [weak self] response in
            let leaves = response != .alertSecondButtonReturn
            completionHandler(leaves)
            if !leaves { self?.pane(for: webView)?.isClosing = false }
        }
    }
}
