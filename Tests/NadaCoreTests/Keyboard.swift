import AppKit
import Testing
import WebKit

@MainActor
enum Keyboard {
    static func type(_ keys: [String], in webView: WKWebView) async throws {
        let window = webView.window ?? NSWindow(contentRect: webView.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        if webView.window == nil { window.contentView = webView }
        window.makeFirstResponder(webView)
        _ = try await webView.callAsyncJavaScript("""
            if (window.released === undefined) addEventListener("keyup", () => window.released++, true);
            window.released = 0;
            """, contentWorld: world)
        for key in keys {
            let escape = key == "Escape"
            for type in [NSEvent.EventType.keyDown, .keyUp] {
                let event = try #require(NSEvent.keyEvent(
                    with: type,
                    location: .zero,
                    modifierFlags: key != key.lowercased() && !escape ? .shift : [],
                    timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber,
                    context: nil,
                    characters: escape ? "\u{1b}" : key,
                    charactersIgnoringModifiers: escape ? "\u{1b}" : key,
                    isARepeat: false,
                    keyCode: escape ? 53 : codes[key.lowercased()] ?? 0
                ))
                type == .keyDown ? webView.keyDown(with: event) : webView.keyUp(with: event)
            }
        }
        for _ in 0..<500 where try await released(in: webView) < keys.count {
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(try await released(in: webView) >= keys.count, "la página no ha recibido todas las teclas")
        try await Task.sleep(for: .milliseconds(450))
        withExtendedLifetime(window) {}
    }

    private static let world = WKContentWorld.world(name: "teclado")

    private static func released(in webView: WKWebView) async throws -> Int {
        try await webView.callAsyncJavaScript("return window.released", contentWorld: world) as? Int ?? 0
    }

    private static let codes: [String: UInt16] = [
        "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13, "e": 14, "r": 15,
        "y": 16, "t": 17, "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46,
    ]
}
