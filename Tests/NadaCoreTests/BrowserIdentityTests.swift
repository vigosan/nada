import Testing
@testable import NadaCore

@Suite("Nada se presenta con la versión del Safari de este Mac, para que ninguna web la dé por antigua")
struct BrowserIdentityTests {
    @Test("usa la versión instalada")
    func followsTheInstalledSafari() {
        #expect(BrowserIdentity.name(safari: "26.6.2") == "Version/26.6.2 Safari/605.1.15")
        #expect(BrowserIdentity.name(safari: "18.4") == "Version/18.4 Safari/605.1.15")
    }

    @Test("sin Safari, o con una versión que no parece tal, usa una conocida", arguments: [nil, "", "26 beta", "26.0\r\nX: 1"])
    func fallsBackToAKnownVersion(version: String?) {
        #expect(BrowserIdentity.name(safari: version) == "Version/26.0 Safari/605.1.15")
    }
}
