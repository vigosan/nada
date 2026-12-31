import AppKit
import NadaCore
import WebKit

enum ExtensionUpdates {
    static let folder = URL.applicationSupportDirectory.appending(path: "Nada/extension-updates")

    static func version(of folder: URL) -> String? {
        guard let manifest = try? Data(contentsOf: folder.appending(path: "manifest.json")),
              let json = try? JSONSerialization.jsonObject(with: manifest) as? [String: Any] else { return nil }
        return json["version"] as? String
    }

    static func apply(from downloads: URL, to installed: URL) {
        let files = FileManager.default
        for download in (try? files.contentsOfDirectory(at: downloads, includingPropertiesForKeys: nil)) ?? [] {
            let current = installed.appending(path: download.lastPathComponent)
            do {
                if let old = version(of: current), let new = version(of: download), ChromeStore.isNewer(new, than: old) {
                    _ = try files.replaceItemAt(current, withItemAt: download)
                } else {
                    try files.removeItem(at: download)
                }
            } catch {
                NSLog("La extensión %@ no se pudo actualizar: %@", download.lastPathComponent, "\(error)")
            }
        }
    }

    static func newAccess(in new: WKWebExtension, over old: WKWebExtension) -> [String] {
        let permissions = new.requestedPermissions.subtracting(old.requestedPermissions).map(\.rawValue)
        let sites = new.allRequestedMatchPatterns.filter { site in
            !old.allRequestedMatchPatterns.contains { $0.matches(site) }
        }.map(\.string)
        return permissions.sorted() + sites.sorted()
    }
}

extension ExtensionsModule {
    private static let checkedKey = "extensions.updatesChecked"
    private static let refusedKey = "extensions.updatesRefused"

    @MainActor
    func checkForUpdates() async {
        let checked = UserDefaults.standard.object(forKey: Self.checkedKey) as? Date
        guard FilterUpdate.isDue(lastUpdate: checked, now: Date()), let present = try? installedStoreExtensions, !present.isEmpty else { return }
        let versions = present.reduce(into: [String: String]()) { versions, identifier in
            versions[identifier] = ExtensionUpdates.version(of: ExtensionUpdates.folder.appending(path: identifier))
                ?? ExtensionUpdates.version(of: Self.folder.appending(path: identifier))
        }
        do {
            let (answer, _) = try await URLSession.shared.data(from: ChromeStore.updateCheck(versions))
            UserDefaults.standard.set(Date(), forKey: Self.checkedKey)
            let refused = UserDefaults.standard.dictionary(forKey: Self.refusedKey) as? [String: String] ?? [:]
            for (identifier, version) in ChromeStore.updates(in: answer, for: versions).sorted(by: { $0.key < $1.key }) where refused[identifier] != version {
                await stageUpdate(of: identifier, version)
            }
        } catch {
            NSLog("No se pudieron comprobar las extensiones: %@", "\(error)")
        }
    }

    @MainActor
    private func stageUpdate(of identifier: String, _ version: String) async {
        do {
            let unpacked = try await download(identifier)
            let new = try await WKWebExtension(resourceBaseURL: unpacked)
            let old = try await WKWebExtension(resourceBaseURL: Self.folder.appending(path: identifier))
            let access = ExtensionUpdates.newAccess(in: new, over: old)
            if !access.isEmpty {
                guard let browser else { return }
                let answer = await withCheckedContinuation { continuation in
                    browser.ask(
                        Strings.updateWantsMoreQuestion(old.displayName ?? identifier)[appLanguage],
                        detail: Strings.updateWantsMoreDetail(access.joined(separator: ", "))[appLanguage],
                        buttons: [Strings.dontUpdate[appLanguage], Strings.update[appLanguage]]
                    ) { continuation.resume(returning: $0) }
                }
                guard answer == .alertSecondButtonReturn else {
                    var refused = UserDefaults.standard.dictionary(forKey: Self.refusedKey) ?? [:]
                    refused[identifier] = version
                    UserDefaults.standard.set(refused, forKey: Self.refusedKey)
                    return
                }
            }
            let staged = ExtensionUpdates.folder.appending(path: identifier)
            try FileManager.default.createDirectory(at: ExtensionUpdates.folder, withIntermediateDirectories: true)
            try? FileManager.default.removeItem(at: staged)
            try FileManager.default.moveItem(at: unpacked, to: staged)
            NSLog("La extensión %@ se actualizará a %@ al volver a abrir Nada", identifier, version)
        } catch {
            NSLog("La extensión %@ no se pudo actualizar: %@", identifier, "\(error)")
        }
    }
}
