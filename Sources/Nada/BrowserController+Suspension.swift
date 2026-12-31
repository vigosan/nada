import Foundation
import NadaCore
import WebKit

extension BrowserController {
    func edited(_ webView: WKWebView) {
        pane(for: webView)?.hasEdits = true
    }

    func suspendIdlePanes(at now: TimeInterval) {
        visiblePanes.forEach { $0.lastSeen = now }
        guard let limit = config.suspendsTabsAfter else { return }
        for tab in tabs.tabs {
            for (id, pane) in tab.panes where now - pane.lastSeen >= limit && canSuspend(pane) {
                suspend(pane, id, in: tab)
            }
        }
    }

    private func canSuspend(_ pane: Pane) -> Bool {
        let webView = pane.webView
        return ["http", "https"].contains(webView.url?.scheme) && pane.pending == nil && pane.failedURL == nil
            && !pane.hasMedia && !pane.hasEdits && pane.questions.isEmpty && !webView.isLoading
            && webView.cameraCaptureState == .none && webView.microphoneCaptureState == .none
            && !activeDownloads.values.contains { $0.download.webView === webView }
    }

    private func suspend(_ pane: Pane, _ id: Int, in tab: Tab) {
        guard let page = pane.sessionPage else { return }
        let resting = makePane(configuration: WKWebViewConfiguration())
        resting.pending = page
        resting.recordedURL = pane.recordedURL
        resting.lastSeen = pane.lastSeen
        tab.panes[id] = resting
        extensions?.didReplaceTab(pane, with: resting)
    }
}
