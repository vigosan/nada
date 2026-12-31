import AppKit
import NadaCore
import WebKit

final class Question {
    let alert: NSAlert
    private var completion: ((NSApplication.ModalResponse) -> Void)?

    init(_ alert: NSAlert, completion: @escaping (NSApplication.ModalResponse) -> Void) {
        self.alert = alert
        self.completion = completion
    }

    func answer(_ response: NSApplication.ModalResponse) {
        let completion = completion
        self.completion = nil
        completion?(response)
    }
}

extension BrowserController {
    private static let setAside = NSApplication.ModalResponse(rawValue: -7001)

    func ask(
        _ message: String,
        detail: String,
        buttons: [String],
        accessory: NSView? = nil,
        completion: @escaping (NSApplication.ModalResponse) -> Void
    ) {
        alert(message, detail, buttons, accessory).beginSheetModal(for: window, completionHandler: completion)
    }

    func ask(
        from webView: WKWebView,
        _ message: String,
        detail: String,
        buttons: [String],
        accessory: NSView? = nil,
        completion: @escaping (NSApplication.ModalResponse) -> Void
    ) {
        guard let pane = pane(for: webView) else { return completion(.abort) }
        pane.questions.append(Question(alert(message, detail, buttons, accessory), completion: completion))
        questionsChanged()
    }

    func askFromScript(
        _ webView: WKWebView,
        _ message: String,
        frame: WKFrameInfo,
        buttons: [String],
        accessory: NSView? = nil,
        completion: @escaping (NSApplication.ModalResponse) -> Void
    ) {
        guard let pane = pane(for: webView), !pane.isSilenced else { return completion(.abort) }
        let alert = alert(message, frame.securityOrigin.host, buttons, accessory)
        alert.showsSuppressionButton = pane.hasAsked
        alert.suppressionButton?.title = Strings.silenceDialogs[appLanguage]
        pane.hasAsked = true
        pane.questions.append(Question(alert) { [weak pane] response in
            pane?.isSilenced = alert.suppressionButton?.state == .on
            completion(response)
        })
        questionsChanged()
    }

    func showQuestion() {
        let waiting = visiblePanes.flatMap(\.questions)
        if let shown = shownQuestion, !waiting.contains(where: { $0 === shown }) {
            window.endSheet(shown.alert.window, returnCode: Self.setAside)
        }
        guard shownQuestion == nil, window.attachedSheet == nil, let question = waiting.first else { return }
        shownQuestion = question
        question.alert.beginSheetModal(for: window) { [weak self] response in
            self?.shownQuestion = nil
            guard response != Self.setAside else { return }
            self?.panesInOrder.forEach { $0.questions.removeAll { $0 === question } }
            question.answer(response)
        }
    }

    func abandonQuestions(of pane: Pane) {
        let questions = pane.questions
        pane.questions = []
        questions.forEach { $0.answer(.abort) }
        if let shown = shownQuestion, questions.contains(where: { $0 === shown }) {
            window.endSheet(shown.alert.window, returnCode: .abort)
        }
    }

    func windowDidEndSheet(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in self?.questionsChanged() }
    }

    private func alert(_ message: String, _ detail: String, _ buttons: [String], _ accessory: NSView?) -> NSAlert {
        let alert = NSAlert()
        alert.messageText = message
        alert.informativeText = detail
        alert.accessoryView = accessory
        buttons.forEach { alert.addButton(withTitle: $0) }
        return alert
    }
}
