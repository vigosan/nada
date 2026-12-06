import Foundation
import Testing
import WebKit
@testable import NadaCore

@MainActor
@Suite("Los anuncios de YouTube llegan en el mismo JSON que el vídeo, así que ninguna regla por URL los quita: hay que borrarlos de la respuesta antes de que el reproductor la lea", .serialized)
struct YouTubeAdsTests {
    private let response = #"{"adPlacements":[1],"adSlots":[2],"playerAds":[3],"streamingData":{"formats":[4]}}"#

    private func run(_ script: String, on address: String) async throws -> String {
        let configuration = WKWebViewConfiguration()
        configuration.userContentController.addUserScript(
            WKUserScript(source: YouTubeAds.prune, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        )
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 400, height: 300), configuration: configuration)
        webView.loadHTMLString("<body><script>\(script)</script></body>", baseURL: URL(string: address))
        while webView.isLoading { try await Task.sleep(for: .milliseconds(20)) }
        let result = try await webView.callAsyncJavaScript("return JSON.stringify(await window.result)", contentWorld: .page)
        return try #require(result as? String)
    }

    @Test("la primera carga del vídeo trae los anuncios incrustados en la página y salen sin ellos")
    func initialResponseHasNoAds() async throws {
        let result = try await run("var ytInitialPlayerResponse = \(response); window.result = ytInitialPlayerResponse;", on: "https://www.youtube.com/watch?v=x")
        #expect(result == #"{"streamingData":{"formats":[4]}}"#)
    }

    @Test("al pasar de un vídeo a otro la respuesta llega por fetch, y también sale sin anuncios")
    func fetchedResponseHasNoAds() async throws {
        let result = try await run("window.result = new Response('\(response)').json();", on: "https://www.youtube.com/watch?v=x")
        #expect(result == #"{"streamingData":{"formats":[4]}}"#)
    }

    @Test("cuando la respuesta viene envuelta en playerResponse, los anuncios de dentro también se van")
    func nestedResponseHasNoAds() async throws {
        let result = try await run("window.result = JSON.parse('{\"playerResponse\":\(response)}');", on: "https://www.youtube.com/watch?v=x")
        #expect(result == #"{"playerResponse":{"streamingData":{"formats":[4]}}}"#)
    }

    @Test("los vídeos incrustados en otras webs vienen de youtube-nocookie y tampoco traen anuncios")
    func embedsHaveNoAds() async throws {
        let result = try await run("window.result = JSON.parse('\(response)');", on: "https://www.youtube-nocookie.com/embed/x")
        #expect(result == #"{"streamingData":{"formats":[4]}}"#)
    }

    @Test("fuera de YouTube no toca nada: otra web puede usar esos nombres para sus propios datos")
    func otherSitesAreLeftAlone() async throws {
        let result = try await run("window.result = JSON.parse('\(response)');", on: "https://example.com/")
        #expect(result == response)
    }
}
