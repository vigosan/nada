import Foundation

public enum ChromeStore {
    public static let installMessage = "nadaStoreInstall"

    public static let pageScript = #"""
    (() => {
      if (location.hostname !== "chromewebstore.google.com") return;
      const agent = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) \#(ExtensionShim.userAgentSuffix)";
      Object.defineProperty(Navigator.prototype, "userAgent", { get: () => agent });
      Object.defineProperty(Navigator.prototype, "vendor", { get: () => "Google Inc." });
      const answer = (args, ...values) => {
        const callback = args.find((arg) => typeof arg === "function");
        if (callback) setTimeout(() => callback(...values), 0);
      };
      const events = { addListener() {}, removeListener() {} };
      const runtime = { lastError: undefined };
      window.chrome = {
        runtime,
        extension: runtime,
        management: {
          getAll: (...args) => answer(args, []),
          onInstalled: events,
          onUninstalled: events,
          onEnabled: events,
          onDisabled: events,
        },
        webstorePrivate: {
          getReferrerChain: (...args) => answer(args, ""),
          isInIncognitoMode: (...args) => answer(args, false),
          shouldShowEnterprisePromotionBanner: (...args) => answer(args, false),
          getFullChromeVersion: (...args) => answer(args, { version_number: "\#(ExtensionShim.chromeVersion).0.0.0" }),
          getExtensionStatus: (...args) => answer(args, "installable"),
          beginInstallWithManifest3: (details, ...args) => {
            window.webkit.messageHandlers.\#(installMessage).postMessage(details.id).then((installed) => {
              runtime.lastError = installed ? undefined : { message: "User cancelled install" };
              answer(args, installed ? "" : "user_cancelled");
              setTimeout(() => { runtime.lastError = undefined; }, 0);
            });
          },
          completeInstall: (...args) => answer(args),
        },
      };
    })();
    """#

    public static func identifier(in text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let isIdentifier: (String) -> Bool = { $0.count == 32 && $0.allSatisfy { ("a"..."p").contains($0) } }
        if isIdentifier(trimmed) { return trimmed }
        guard let url = URL(string: trimmed), let host = url.host() else { return nil }
        if host == "consent.google.com" {
            let target = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "continue" }?.value
            return target.flatMap { $0.contains("consent.google.com") ? nil : identifier(in: $0) }
        }
        guard ["chromewebstore.google.com", "chrome.google.com"].contains(host),
              url.pathComponents.contains("detail") else { return nil }
        return url.pathComponents.last.flatMap { isIdentifier($0) ? $0 : nil }
    }

    public static func download(_ identifier: String) -> URL {
        var components = URLComponents(string: "https://clients2.google.com/service/update2/crx")!
        components.percentEncodedQuery =
            "response=redirect&prodversion=\(ExtensionShim.chromeVersion).0&acceptformat=crx3&x=id%3D\(identifier)%26uc"
        return components.url!
    }

    public static func updateCheck(_ installed: [String: String]) -> URL {
        var components = URLComponents(string: "https://clients2.google.com/service/update2/crx")!
        components.percentEncodedQuery =
            "response=updatecheck&prodversion=\(ExtensionShim.chromeVersion).0&acceptformat=crx3"
            + installed.sorted { $0.key < $1.key }.map { "&x=id%3D\($0.key)%26v%3D\($0.value.filter { $0.isNumber || $0 == "." })%26uc" }.joined()
        return components.url!
    }

    public static func updates(in answer: Data, for installed: [String: String]) -> [String: String] {
        let reader = UpdateReader()
        let parser = XMLParser(data: answer)
        parser.delegate = reader
        guard parser.parse() else { return [:] }
        return reader.versions.filter { identifier, version in
            installed[identifier].map { isNewer(version, than: $0) } ?? false
        }
    }

    public static func isNewer(_ version: String, than old: String) -> Bool {
        let new = version.split(separator: ".").map { Int($0) ?? 0 }
        let old = old.split(separator: ".").map { Int($0) ?? 0 }
        let count = max(new.count, old.count)
        let padded = { (parts: [Int]) in parts + Array(repeating: 0, count: count - parts.count) }
        return padded(old).lexicographicallyPrecedes(padded(new))
    }

    public static func archive(in package: Data) -> Data? {
        let bytes = [UInt8](package.prefix(12))
        guard bytes.count == 12, bytes.prefix(4).elementsEqual("Cr24".utf8), bytes[4] == 3 else { return nil }
        let header = bytes[8...11].reversed().reduce(0) { $0 << 8 | Int($1) }
        guard package.count > 12 + header + 4 else { return nil }
        let archive = package.dropFirst(12 + header)
        return archive.prefix(4).elementsEqual([0x50, 0x4B, 0x03, 0x04]) ? Data(archive) : nil
    }
}

private final class UpdateReader: NSObject, XMLParserDelegate {
    var versions: [String: String] = [:]
    private var identifier: String?

    func parser(
        _ parser: XMLParser,
        didStartElement element: String,
        namespaceURI: String?,
        qualifiedName: String?,
        attributes: [String: String] = [:]
    ) {
        if element == "app" { identifier = attributes["appid"] }
        if element == "updatecheck", attributes["status"] == "ok", let identifier { versions[identifier] = attributes["version"] }
    }
}
