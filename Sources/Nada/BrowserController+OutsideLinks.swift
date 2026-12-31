import AppKit
import NadaCore
import WebKit

struct OtherApps {
    var name: (URL) -> String?
    var open: (URL) -> Void

    static let installed = OtherApps(
        name: { url in
            NSWorkspace.shared.urlForApplication(toOpen: url).map { $0.deletingPathExtension().lastPathComponent }
        },
        open: { NSWorkspace.shared.open($0) }
    )
}

extension WKNavigationAction {
    var isByPerson: Bool {
        responds(to: Selector(("_isUserInitiated"))) && value(forKey: "_isUserInitiated") as? Bool == true
    }
}

extension BrowserController {
    func openOutside(_ url: URL, asked action: WKNavigationAction, in webView: WKWebView) {
        guard let pane = pane(for: webView), let scheme = url.scheme?.lowercased() else { return }
        let byPerson = action.isByPerson
        guard let app = otherApps.name(url) else {
            guard byPerson else { return }
            return ask(from: webView, Strings.noAppForLink(scheme)[appLanguage], detail: "", buttons: [Strings.ok[appLanguage]]) { _ in }
        }
        guard OutsideLink.asks(url, byPerson: byPerson) else { return otherApps.open(url) }
        guard pane.questions.isEmpty, byPerson || !pane.refusedSchemes.contains(scheme) else { return }
        ask(
            from: webView,
            Strings.openInApp(app)[appLanguage],
            detail: Strings.wantsToOpenApp(action.sourceFrame.securityOrigin.host)[appLanguage],
            buttons: [Strings.open[appLanguage], Strings.cancel[appLanguage]]
        ) { [weak self, weak pane] response in
            guard response == .alertFirstButtonReturn else {
                pane?.refusedSchemes.insert(scheme)
                return
            }
            self?.otherApps.open(url)
        }
    }
}
