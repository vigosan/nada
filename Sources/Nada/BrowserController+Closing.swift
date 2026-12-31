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

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        let leaves = Self.decision(later: { [weak self] in if $0 { self?.window.close() } }) { decide in
            Self.confirmLeaving([self], completion: decide)
        }
        return leaves == true
    }

    static func decision(later: @escaping (Bool) -> Void, _ ask: (@escaping (Bool) -> Void) -> Void) -> Bool? {
        var isLate = false
        var decision: Bool?
        ask { isLate ? later($0) : (decision = $0) }
        isLate = true
        return decision
    }

    static func confirmLeaving(_ browsers: [BrowserController], completion: @escaping (Bool) -> Void) {
        let open = browsers.filter { !$0.hasClosed }
        confirmLeavingPages(of: open[...]) { leaves in
            let busy = open.filter { $0.downloads.running > 0 }
            guard leaves, let first = busy.first else { return completion(leaves) }
            first.confirmLeavingDownloads(count: busy.map(\.downloads.running).reduce(0, +)) { leaves in
                if leaves { busy.forEach { $0.cancelDownloads() } }
                completion(leaves)
            }
        }
    }

    static func confirmLeavingPages(of browsers: ArraySlice<BrowserController>, completion: @escaping (Bool) -> Void) {
        guard let first = browsers.first else { return completion(true) }
        first.confirmLeavingPages { leaves in
            leaves ? confirmLeavingPages(of: browsers.dropFirst(), completion: completion) : completion(false)
        }
    }

    private func confirmLeavingPages(_ completion: @escaping (Bool) -> Void) {
        guard !isLeaving else { return completion(false) }
        let watchful = panesInOrder.filter { $0.pending == nil && !canCloseNow($0.webView) }
        guard !watchful.isEmpty else { return completion(true) }
        isLeaving = true
        var unanswered = watchful.count
        var objecting: [Pane] = []
        for pane in watchful {
            askAboutLeaving(pane) { [weak self] objects in
                if objects { objecting.append(pane) }
                unanswered -= 1
                guard unanswered == 0, let self else { return }
                confirmLosingChanges(in: watchful.filter { pane in objecting.contains { $0 === pane } }) { leaves in
                    self.isLeaving = false
                    completion(leaves)
                }
            }
        }
    }

    private func askAboutLeaving(_ pane: Pane, _ completion: @escaping (Bool) -> Void) {
        pane.isSilent = true
        pane.answerAboutLeaving = { [weak pane] objects in
            pane?.answerAboutLeaving = nil
            completion(objects)
        }
        pane.webView.evaluateJavaScript("0") { [weak pane] _, _ in
            pane?.isSilent = false
            pane?.answerAboutLeaving?(false)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.patience) { [weak pane] in
            guard let pane else { return }
            pane.answerAboutLeaving?(pane.hasEdits || !pane.questions.isEmpty)
        }
    }

    private func confirmLosingChanges(in panes: [Pane], _ completion: @escaping (Bool) -> Void) {
        guard let first = panes.first else { return completion(true) }
        activate(first)
        window.makeKeyAndOrderFront(nil)
        ask(
            Strings.unsavedChanges[appLanguage],
            detail: Strings.changesWouldBeLost(in: panes.map { $0.address?.host() ?? $0.title })[appLanguage],
            buttons: [Strings.leave[appLanguage], Strings.stay[appLanguage]]
        ) { completion($0 == .alertFirstButtonReturn) }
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
            if let answer = pane.answerAboutLeaving {
                completionHandler(false)
                return answer(true)
            }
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
