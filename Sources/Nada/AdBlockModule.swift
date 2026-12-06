import NadaCore
import WebKit

final class AdBlockModule: BrowserModule {
    private let content = WKUserContentController()
    private var lists: [WKContentRuleList] = []
    private var enabled = !UserDefaults.standard.bool(forKey: "adblock.disabled")
    private var loading = 0
    private var generation = 0
    private var waiting: [() -> Void] = []

    private let scripts = [
        WKUserScript(source: ConsentWalls.unlockScroll, injectionTime: .atDocumentStart, forMainFrameOnly: true),
        WKUserScript(source: ConsentWalls.rejectYouTube, injectionTime: .atDocumentStart, forMainFrameOnly: true),
        WKUserScript(source: YouTubeAds.prune, injectionTime: .atDocumentStart, forMainFrameOnly: false),
        WKUserScript(source: YouTubeAds.hide, injectionTime: .atDocumentStart, forMainFrameOnly: true),
    ]

    init() {
        if enabled { scripts.forEach(content.addUserScript) }
        load()
        update()
    }

    var commands: [ModuleCommand] {
        []
    }

    func configure(_ configuration: WKWebViewConfiguration) {
        configuration.userContentController = content
    }

    var settings: [Setting] {
        [Setting(id: "adblock.enabled", title: Strings.adBlocking[appLanguage], value: Strings.adBlockingValue(enabled)[appLanguage])]
    }

    func run(_ commandID: String) {}

    func whenReady(_ action: @escaping () -> Void) {
        if loading == 0 {
            action()
        } else {
            waiting.append(action)
        }
    }


    func changeSetting(_ settingID: String) {
        toggle()
    }

    func preferencesChanged() {
        guard enabled == UserDefaults.standard.bool(forKey: "adblock.disabled") else { return }
        enabled.toggle()
        apply()
    }

    private func toggle() {
        enabled.toggle()
        UserDefaults.standard.set(!enabled, forKey: "adblock.disabled")
        apply()
    }

    private func apply() {
        scripts.forEach { content.setUserScript($0, enabled: enabled) }
        if enabled {
            lists.forEach(content.add)
        } else {
            content.removeAllContentRuleLists()
        }
    }

    private var updated: URL {
        URL.applicationSupportDirectory.appending(path: "Nada/filters")
    }

    private func load() {
        let bundled = Bundle.main.resourceURL?.appending(path: "filters")
        let directory = FileManager.default.fileExists(atPath: updated.path) ? updated : bundled ?? updated
        let files = ((try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.contentModificationDateKey]
        )) ?? []).filter { $0.pathExtension == "json" }
        guard let store = WKContentRuleListStore.default(), !files.isEmpty else {
            NSLog("Bloqueo de anuncios sin filtros en %@: ejecuta make filters", directory.path)
            return
        }
        let identifiers = files.map(identifier)
        var compiled: [WKContentRuleList] = []
        var pending = files.count
        loading += 1
        generation += 1
        let current = generation
        for (file, identifier) in zip(files, identifiers) {
            compile(file, identifier, in: store) { [weak self] list in
                list.map { compiled.append($0) }
                pending -= 1
                guard pending == 0 else { return }
                self?.replace(with: compiled, keeping: identifiers, in: store, current: current)
            }
        }
    }

    private func compile(_ file: URL, _ identifier: String, in store: WKContentRuleListStore, then done: @escaping (WKContentRuleList?) -> Void) {
        store.lookUpContentRuleList(forIdentifier: identifier) { cached, _ in
            if let cached { return done(cached) }
            guard let json = try? String(contentsOf: file, encoding: .utf8) else {
                NSLog("Bloqueo de anuncios: no se puede leer %@", file.path)
                return done(nil)
            }
            store.compileContentRuleList(forIdentifier: identifier, encodedContentRuleList: json) { compiled, error in
                if let error {
                    NSLog("Bloqueo de anuncios: %@ no compila: %@", file.lastPathComponent, "\(error)")
                }
                done(compiled)
            }
        }
    }

    private func replace(with compiled: [WKContentRuleList], keeping identifiers: [String], in store: WKContentRuleListStore, current: Int) {
        if current == generation {
            lists = compiled
            content.removeAllContentRuleLists()
            if enabled { lists.forEach(content.add) }
            store.getAvailableContentRuleListIdentifiers { available in
                for stale in available ?? [] where !identifiers.contains(stale) {
                    store.removeContentRuleList(forIdentifier: stale) { _ in }
                }
            }
        }
        loading -= 1
        guard loading == 0 else { return }
        waiting.forEach { $0() }
        waiting = []
    }

    private func update() {
        let last = UserDefaults.standard.object(forKey: "adblock.filtersUpdated") as? Date
        guard FilterUpdate.isDue(lastUpdate: last, now: Date()) else { return }
        let directory = updated
        Task.detached {
            do {
                let (archive, response) = try await URLSession.shared.download(from: FilterUpdate.source)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw FilterArchiveError() }
                try FilterUpdate.install(archive, into: directory)
                await MainActor.run {
                    UserDefaults.standard.set(Date(), forKey: "adblock.filtersUpdated")
                    self.load()
                }
            } catch {
                NSLog("Bloqueo de anuncios: no se pudieron renovar las listas: %@", "\(error)")
            }
        }
    }

    private func identifier(for file: URL) -> String {
        let modified = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
        return "\(file.deletingPathExtension().lastPathComponent)-\(Int(modified?.timeIntervalSince1970 ?? 0))"
    }
}
