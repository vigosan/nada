import AppKit
import NadaCore
import WebKit

extension BrowserController {
    func answer(_ request: RemoteRequest) async -> RemoteResponse {
        switch request {
        case .open(let address):
            guard let url = resolve(address) else { return RemoteResponse(ok: false, output: Strings.cannotOpenAddress(address)[appLanguage]) }
            open(url)
            return RemoteResponse(ok: true, output: "")
        case .tabs(let json):
            return RemoteResponse(ok: true, output: RemoteTab.render(remoteTabs, json: json))
        case .eval(let script):
            return await evaluate(script)
        case .text:
            return await evaluate("document.body.innerText")
        case .markdown(let tab):
            return await markdown(tab: tab)
        case .screenshot(let path):
            return await screenshot(to: path)
        }
    }

    private func markdown(tab number: Int?) async -> RemoteResponse {
        if let number, number < 1 || number > tabs.tabs.count {
            return RemoteResponse(ok: false, output: Strings.noTab(number)[appLanguage])
        }
        guard let pane = number.map({ tabs.tabs[$0 - 1].focused }) ?? focusedPane, !pane.isBlank else {
            return RemoteResponse(ok: false, output: Strings.noActivePage[appLanguage])
        }
        guard pane.pending == nil else { return RemoteResponse(ok: false, output: Strings.tabNotLoaded[appLanguage]) }
        do {
            return RemoteResponse(ok: true, output: try await run("return " + Markdown.script, in: pane.webView, world: .defaultClient))
        } catch {
            return RemoteResponse(ok: false, output: message(of: error))
        }
    }

    private func evaluate(_ script: String) async -> RemoteResponse {
        guard let webView = focusedPane?.webView else { return RemoteResponse(ok: false, output: Strings.noActivePage[appLanguage]) }
        do {
            return RemoteResponse(ok: true, output: try await run("return (\n\(script)\n);", in: webView))
        } catch where message(of: error).hasPrefix("SyntaxError") {
            do {
                return RemoteResponse(ok: true, output: try await run(script, in: webView))
            } catch {
                return RemoteResponse(ok: false, output: message(of: error))
            }
        } catch {
            return RemoteResponse(ok: false, output: message(of: error))
        }
    }

    private func run(_ body: String, in webView: WKWebView, world: WKContentWorld = .page) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            webView.callAsyncJavaScript(body, arguments: [:], in: nil, in: world) { result in
                continuation.resume(with: result.map { RemoteResult.render($0) })
            }
        }
    }

    private func message(of error: Error) -> String {
        (error as NSError).userInfo["WKJavaScriptExceptionMessage"] as? String ?? error.localizedDescription
    }

    private func screenshot(to path: String) async -> RemoteResponse {
        guard let webView = focusedPane?.webView else { return RemoteResponse(ok: false, output: Strings.noActivePage[appLanguage]) }
        do {
            let image = try await webView.takeSnapshot(configuration: nil)
            guard let tiff = image.tiffRepresentation,
                  let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:])
            else { return RemoteResponse(ok: false, output: Strings.screenshotNotPNG[appLanguage]) }
            try png.write(to: URL(fileURLWithPath: path))
            return RemoteResponse(ok: true, output: path)
        } catch {
            return RemoteResponse(ok: false, output: error.localizedDescription)
        }
    }
}
