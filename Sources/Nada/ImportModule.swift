import AppKit
import NadaCore
import WebKit

final class ImportModule: BrowserModule {
    typealias Ask = (String, String, [String], @escaping (NSApplication.ModalResponse) -> Void) -> Void

    private static let prefix = "import:"
    private static let fullDiskAccess = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")!
    private let library: Library
    private let ask: Ask

    init(library: Library, ask: @escaping Ask) {
        self.library = library
        self.ask = ask
    }

    var commands: [ModuleCommand] {
        ImportSource.available(home: .homeDirectory) { FileManager.default.fileExists(atPath: $0.path) }.map {
            ModuleCommand(id: Self.prefix + $0.rawValue, title: Strings.importFrom($0.name)[appLanguage])
        }
    }

    var settings: [Setting] {
        []
    }

    func configure(_ configuration: WKWebViewConfiguration) {}

    func changeSetting(_ settingID: String) {}

    func run(_ commandID: String) {
        guard commandID.hasPrefix(Self.prefix), let source = ImportSource(rawValue: String(commandID.dropFirst(Self.prefix.count))) else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let result = Result { try Self.read(source) }.mapError { error -> Error in
                source == .safari && BrowserImport.isPermissionDenied(error) ? NeedsFullDiskAccess() : error
            }
            DispatchQueue.main.async { self.finish(source, result) }
        }
    }

    private nonisolated static func read(_ source: ImportSource) throws -> (bookmarks: [Bookmark], history: [HistoryEntry]) {
        let home = URL.homeDirectory
        let files = FileManager.default
        let marks = source.bookmarks(home: home)
        let visits = source.history(home: home)
        let bookmarks = try files.fileExists(atPath: marks.path)
            ? source == .safari
                ? BrowserImport.safariBookmarks(Data(contentsOf: marks), readingList: Strings.readingList[appLanguage])
                : BrowserImport.chromiumBookmarks(Data(contentsOf: marks), browser: source.name)
            : []
        let history = try files.fileExists(atPath: visits.path)
            ? source == .safari ? BrowserImport.safariHistory(at: visits) : BrowserImport.chromiumHistory(at: visits)
            : []
        return (bookmarks, history)
    }

    private func finish(_ source: ImportSource, _ result: Result<(bookmarks: [Bookmark], history: [HistoryEntry]), Error>) {
        switch result {
        case .success(let imported):
            let added = library.bookmarks.absorb(imported.bookmarks)
            let seen = BrowserImport.seen(imported.history, at: Date())
            let pages = library.history.absorb(seen)
            library.visits.absorb(seen)
            library.saveBookmarks()
            library.saveHistory()
            ask(Strings.imported(bookmarks: added, pages: pages, from: source.name)[appLanguage], "", [Strings.ok[appLanguage]]) { _ in }
        case .failure(is NeedsFullDiskAccess):
            ask(
                Strings.safariNeedsFullDiskAccess[appLanguage],
                Strings.fullDiskAccessDetail[appLanguage],
                [Strings.openSystemSettings[appLanguage], Strings.cancel[appLanguage]]
            ) { response in
                if response == .alertFirstButtonReturn { NSWorkspace.shared.open(Self.fullDiskAccess) }
            }
        case .failure(let error):
            let detail = (error as? BrowserImport.UnreadableDatabase).map { Strings.cannotRead($0.path)[appLanguage] } ?? error.localizedDescription
            ask(Strings.importFailed[appLanguage], detail, [Strings.ok[appLanguage]]) { _ in }
        }
    }

    private struct NeedsFullDiskAccess: Error {}
}
