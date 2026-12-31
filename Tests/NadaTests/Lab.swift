import AppKit
import NadaCore
import Testing
import WebKit
@testable import Nada

@MainActor
final class Lab {
    let folder = FileManager.default.temporaryDirectory.appending(path: "nada-tests-\(UUID().uuidString)")
    let library: Library
    let browser: BrowserController

    init(modules: [BrowserModule] = [], isPrivate: Bool = false, session: Session? = nil) {
        _ = NSApplication.shared
        library = Library(folder: folder)
        browser = BrowserController(modules: modules, config: Config(text: ""), library: library, isPrivate: isPrivate, session: session)
    }

    deinit {
        try? FileManager.default.removeItem(at: folder)
    }

    var page: WKWebView {
        browser.focusedPane!.webView
    }

    func show(_ html: String, at address: String = "https://sitio.example/") async throws {
        page.loadHTMLString("<!doctype html><title>Prueba</title>" + html, baseURL: URL(string: address))
        try await until("se carga la página") { self.page.title == "Prueba" && !self.page.isLoading }
    }

    func until(_ what: Comment, _ condition: () -> Bool) async throws {
        for _ in 0..<500 where !condition() {
            try await Task.sleep(for: .milliseconds(20))
        }
        try #require(condition(), what)
    }
}
