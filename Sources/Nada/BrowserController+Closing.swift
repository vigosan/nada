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
            pane.hasEdits ? askForSilentPage(pane) : close(pane)
        }
    }

    func closeOnceItAnswers(_ pane: Pane) {
        pane.isSilent = true
        pane.webView.evaluateJavaScript("0") { [weak self, weak pane] _, _ in
            guard let pane else { return }
            pane.isSilent = false
            if pane.isClosing, pane.questions.isEmpty { self?.close(pane) }
        }
    }

    private func askForSilentPage(_ pane: Pane) {
        pane.isAskedToLeave = true
        ask(
            from: pane.webView,
            Strings.unsavedChanges[appLanguage],
            detail: Strings.silentPageDetail(pane.address?.host() ?? pane.title)[appLanguage],
            buttons: [Strings.leave[appLanguage], Strings.stay[appLanguage]]
        ) { [weak self] response in
            let stays = response == .alertSecondButtonReturn
            pane.isAskedToLeave = false
            pane.replyToPage?(!stays)
            pane.replyToPage = nil
            if stays { pane.isClosing = false }
            if response == .alertFirstButtonReturn { self?.close(pane) }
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
        if let pane = pane(for: webView) {
            if pane.isAskedToLeave {
                pane.replyToPage = completionHandler
                return
            }
            if pane.isSilent, !pane.isClosing { return completionHandler(false) }
        }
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
