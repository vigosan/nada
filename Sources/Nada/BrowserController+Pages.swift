import AppKit
import NadaCore
import WebKit

extension BrowserController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        tour.pageLoaded(webView)
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        if webView.url?.scheme != "about" { pane(for: webView)?.failedURL = nil }
        pane(for: webView)?.hasEdits = false
        pane(for: webView)?.hasAsked = false
        pane(for: webView)?.isSilenced = false
        pane(for: webView)?.refusedSchemes = []
        restoreZoom(of: webView)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        showFailure(error, in: webView)
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        showFailure(error, in: webView)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        guard let url = pane(for: webView)?.address else { return }
        showFailure(of: url, reason: Strings.pageClosedUnexpectedly[appLanguage], in: webView)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        preferences: WKWebpagePreferences,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy, WKWebpagePreferences) -> Void
    ) {
        if navigationAction.targetFrame?.isMainFrame == true,
           ExtensionPage.needsNormalPane(from: webView.url, to: navigationAction.request.url),
           let pane = pane(for: webView) {
            decisionHandler(.cancel, preferences)
            leaveExtensionPage(pane, for: navigationAction.request)
            return
        }
        if let url = navigationAction.request.url, OutsideLink.leavesBrowser(url) {
            decisionHandler(.cancel, preferences)
            openOutside(url, asked: navigationAction, in: webView)
            return
        }
        if let url = navigationAction.request.url, ForbiddenPort.stops(url), navigationAction.targetFrame?.isMainFrame != false {
            decisionHandler(.cancel, preferences)
            return explainFailure(of: url, reason: Strings.forbiddenPort(url.port ?? 0)[appLanguage], in: webView)
        }
        let newTab = navigationAction.navigationType == .linkActivated && LinkClick.opensNewTab(
            command: navigationAction.modifierFlags.contains(.command),
            button: navigationAction.buttonNumber
        )
        if newTab, !navigationAction.shouldPerformDownload {
            openInBackground(navigationAction.request)
            decisionHandler(.cancel, preferences)
            return
        }
        if navigationAction.targetFrame?.isMainFrame != false {
            prepare(preferences, for: navigationAction.request.url)
        }
        decisionHandler(navigationAction.shouldPerformDownload ? .download : .allow, preferences)
    }

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationResponse: WKNavigationResponse,
        decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void
    ) {
        let disposition = (navigationResponse.response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Content-Disposition")
        let attachment = disposition?.lowercased().hasPrefix("attachment") == true
        decisionHandler(navigationResponse.canShowMIMEType && !attachment ? .allow : .download)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
        download.delegate = self
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptAlertPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable () -> Void
    ) {
        askFromScript(webView, message, frame: frame, buttons: [Strings.ok[appLanguage]]) { _ in completionHandler() }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable (Bool) -> Void
    ) {
        askFromScript(webView, message, frame: frame, buttons: [Strings.ok[appLanguage], Strings.cancel[appLanguage]]) { completionHandler($0 == .alertFirstButtonReturn) }
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptTextInputPanelWithPrompt prompt: String,
        defaultText: String?,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable (String?) -> Void
    ) {
        let field = NSTextField(string: defaultText ?? "")
        field.frame = NSRect(x: 0, y: 0, width: 260, height: 24)
        askFromScript(webView, prompt, frame: frame, buttons: [Strings.ok[appLanguage], Strings.cancel[appLanguage]], accessory: field) {
            completionHandler($0 == .alertFirstButtonReturn ? field.stringValue : nil)
        }
    }

    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping @MainActor @Sendable ([URL]?) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.beginSheetModal(for: window) { completionHandler($0 == .OK ? panel.urls : nil) }
    }

    func webView(
        _ webView: WKWebView,
        requestMediaCapturePermissionFor origin: WKSecurityOrigin,
        initiatedByFrame frame: WKFrameInfo,
        type: WKMediaCaptureType,
        decisionHandler: @escaping @MainActor @Sendable (WKPermissionDecision) -> Void
    ) {
        let device: CaptureDevice = switch type {
        case .camera: .camera
        case .microphone: .microphone
        default: .cameraAndMicrophone
        }
        let asking = frame.securityOrigin
        let site = SitePermissions.origin(scheme: origin.protocol, host: origin.host, port: origin.port)
        let embedded = SitePermissions.origin(scheme: asking.protocol, host: asking.host, port: asking.port) != site
        if !embedded, let decision = rememberedCapture(site, device) {
            return decisionHandler(decision == .allow ? .grant : .deny)
        }
        ask(
            from: webView,
            Strings.allowCapture(host: asking.host, device)[appLanguage],
            detail: "",
            buttons: CapturePrompt.buttons(embedded: embedded).map { $0[appLanguage] }
        ) { [weak self] response in
            let pressed = response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
            let outcome = CapturePrompt.outcome(button: (0..<3).contains(pressed) ? pressed : nil, embedded: embedded)
            if outcome.remember { self?.rememberCapture(outcome.decision, site, device) }
            decisionHandler(outcome.decision == .allow ? .grant : .deny)
        }
    }

    func webView(
        _ webView: WKWebView,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping @MainActor @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        let space = challenge.protectionSpace
        switch Challenge(method: space.authenticationMethod) {
        case .credentials: askCredentials(for: space, in: webView, completionHandler)
        case .trust: checkTrust(of: space, in: webView, completionHandler)
        case .system: completionHandler(.performDefaultHandling, nil)
        }
    }

    private func checkTrust(
        of space: URLProtectionSpace,
        in webView: WKWebView,
        _ completionHandler: @escaping @MainActor @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard let trust = space.serverTrust, space.host == webView.url?.host(),
              let leaf = (SecTrustCopyCertificateChain(trust) as? [SecCertificate])?.first else {
            completionHandler(.performDefaultHandling, nil)
            return
        }
        let certificate = SecCertificateCopyData(leaf) as Data
        if trustedCertificates.trusts(certificate, host: space.host, port: space.port) {
            completionHandler(.useCredential, URLCredential(trust: trust))
            return
        }
        nonisolated(unsafe) let evaluated = trust
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var failure: CFError?
            let valid = SecTrustEvaluateWithError(evaluated, &failure)
            let reason = failure.map { ($0 as Error).localizedDescription } ?? ""
            DispatchQueue.main.async {
                guard let self, !valid else {
                    completionHandler(.performDefaultHandling, nil)
                    return
                }
                self.ask(
                    from: webView,
                    Strings.invalidCertificate(space.host)[appLanguage],
                    detail: "\(reason)\n\n\(Strings.someoneCouldBeImpersonating[appLanguage])",
                    buttons: [Strings.cancel[appLanguage], Strings.continueAnyway[appLanguage]]
                ) {
                    guard $0 == .alertSecondButtonReturn else {
                        completionHandler(.performDefaultHandling, nil)
                        return
                    }
                    self.trustedCertificates.trust(certificate, host: space.host, port: space.port)
                    completionHandler(.useCredential, URLCredential(trust: evaluated))
                }
            }
        }
    }

    private func askCredentials(
        for space: URLProtectionSpace,
        in webView: WKWebView,
        _ completionHandler: @escaping @MainActor @Sendable (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        let user = NSTextField(frame: NSRect(x: 0, y: 30, width: 260, height: 24))
        user.placeholderString = Strings.user[appLanguage]
        let password = NSSecureTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        password.placeholderString = Strings.password[appLanguage]
        user.nextKeyView = password
        let fields = NSView(frame: NSRect(x: 0, y: 0, width: 260, height: 54))
        fields.addSubview(user)
        fields.addSubview(password)
        ask(
            from: webView,
            Strings.asksForCredentials(space.host)[appLanguage],
            detail: space.realm ?? "",
            buttons: [Strings.signIn[appLanguage], Strings.cancel[appLanguage]],
            accessory: fields
        ) {
            guard $0 == .alertFirstButtonReturn else {
                completionHandler(.performDefaultHandling, nil)
                return
            }
            let credential = URLCredential(user: user.stringValue, password: password.stringValue, persistence: .forSession)
            completionHandler(.useCredential, credential)
        }
    }

    private func showFailure(_ error: Error, in webView: WKWebView) {
        let error = error as NSError
        let interrupted = error.domain == "WebKitErrorDomain" && error.code == 102
        guard error.code != NSURLErrorCancelled, !interrupted,
              let url = error.userInfo[NSURLErrorFailingURLErrorKey] as? URL ?? webView.url else { return }
        explainFailure(of: url, reason: error.localizedDescription, in: webView)
    }

    private func explainFailure(of url: URL, reason: String, in webView: WKWebView) {
        guard pane(for: webView)?.hasEdits == true else { return showFailure(of: url, reason: reason, in: webView) }
        show(notice: "\(Strings.cannotOpen(url.host() ?? url.absoluteString)[appLanguage]). \(reason)", for: 5)
    }

    private func showFailure(of url: URL, reason: String, in webView: WKWebView) {
        pane(for: webView)?.failedURL = url
        webView.loadHTMLString(ErrorPage.html(url: url, reason: reason, language: appLanguage, colors: Theme.colors), baseURL: nil)
    }
}
