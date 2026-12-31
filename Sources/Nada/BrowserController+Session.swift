import Foundation
import NadaCore
import WebKit

extension BrowserController {
    func forgetClosedPages() {
        closedPages = []
    }

    var session: Session? {
        guard config.restoresWindows, !isPrivate else { return nil }
        return Session(pages: tabs.tabs.map(\.sessionPage), active: tabs.activeIndex ?? 0, closed: closedPages)
    }

    func restore(_ session: Session?) {
        closedPages = session?.closed ?? []
        for page in session?.tabs ?? [] {
            let pane = pendingPane(page)
            guard let split = page.split else {
                tabs.append(makeTab(pane))
                continue
            }
            let tab = Tab(layout: split.layout, panes: split.others.mapValues(pendingPane).merging([split.layout.focused: pane]) { $1 })
            tab.layout.preservesZoom = config.preservesZoomOnNavigation
            tabs.append(tab)
        }
        guard let session, !session.tabs.isEmpty else {
            if showsGuide {
                UserDefaults.standard.set(true, forKey: "guide.shown")
                return tour.start()
            }
            addTab(configuration: WKWebViewConfiguration())
            openPalette()
            return
        }
        tabs.select(session.active)
        showActiveTab()
    }

    private func pendingPane(_ page: SessionPage) -> Pane {
        let pane = makePane(configuration: WKWebViewConfiguration())
        pane.pending = page
        extensions?.didOpenTab(pane)
        return pane
    }
}
