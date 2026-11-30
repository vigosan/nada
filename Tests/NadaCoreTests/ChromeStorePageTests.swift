import Foundation
import Testing
import WebKit
@testable import NadaCore

@MainActor
@Suite("El botón «Añadir a Chrome» de la tienda instala la extensión en Nada", .serialized)
struct ChromeStorePageTests {
    private final class Installer: NSObject, WKScriptMessageHandlerWithReply {
        var requested: [String] = []
        var accepts = true

        func userContentController(
            _ controller: WKUserContentController,
            didReceive message: WKScriptMessage,
            replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void
        ) {
            (message.body as? String).map { requested.append($0) }
            replyHandler(accepts, nil)
        }
    }

    private let installer = Installer()

    private func page(at address: String) async throws -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.addScriptMessageHandler(installer, contentWorld: .page, name: ChromeStore.installMessage)
        configuration.userContentController.addUserScript(
            WKUserScript(source: ChromeStore.pageScript, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .page)
        )
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 400, height: 300), configuration: configuration)
        webView.loadHTMLString("<body>tienda</body>", baseURL: URL(string: address))
        while webView.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        return webView
    }

    private func evaluate<Value>(_ script: String, in webView: WKWebView) async throws -> Value? {
        try await webView.callAsyncJavaScript(script, contentWorld: .page) as? Value
    }

    private let store = "https://chromewebstore.google.com/detail/aeblfdkhhhdcdjpifhhbdiojplfjncoa"

    @Test("en la tienda Nada se presenta como Chrome, porque si no la tienda desactiva el botón")
    func theStoreSeesChrome() async throws {
        let webView = try await page(at: store)
        let agent: String = try #require(await evaluate("return navigator.userAgent", in: webView))
        #expect(agent.contains("Chrome/\(ExtensionShim.chromeVersion)"))
        let status: String? = try await evaluate(
            "return await new Promise((resolve) => chrome.webstorePrivate.getExtensionStatus('abc', '{}', resolve))",
            in: webView
        )
        #expect(status == "installable")
    }

    @Test("pulsar el botón pide a Nada que instale esa extensión y le cuenta a la tienda que ya está")
    func addingInstallsInNada() async throws {
        let webView = try await page(at: store)
        let result: String? = try await evaluate(
            "return await new Promise((resolve) => chrome.webstorePrivate.beginInstallWithManifest3({ id: 'aeblfdkhhhdcdjpifhhbdiojplfjncoa', manifest: '{}' }, resolve))",
            in: webView
        )
        #expect(result == "")
        #expect(installer.requested == ["aeblfdkhhhdcdjpifhhbdiojplfjncoa"])
    }

    @Test("si la persona cancela en Nada, la tienda no dice que se instaló")
    func cancellingTellsTheStore() async throws {
        installer.accepts = false
        let webView = try await page(at: store)
        let result: String? = try await evaluate(
            "return await new Promise((resolve) => chrome.webstorePrivate.beginInstallWithManifest3({ id: 'abc' }, resolve))",
            in: webView
        )
        #expect(result == "user_cancelled")
    }

    @Test("fuera de la tienda no toca nada, para que ninguna otra web crea que esto es Chrome ni pueda pedir instalar")
    func otherSitesAreLeftAlone() async throws {
        let webView = try await page(at: "https://example.com/")
        let chrome: String? = try await evaluate("return typeof window.chrome", in: webView)
        #expect(chrome == "undefined")
        let agent: String = try #require(await evaluate("return navigator.userAgent", in: webView))
        #expect(!agent.contains("Chrome/"))
    }
}
