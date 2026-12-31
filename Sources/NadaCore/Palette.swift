import Foundation

public enum PaletteAction: Equatable, Sendable {
    case open(URL)
    case newTab
    case newWindow(private: Bool)
    case closeTab
    case reload
    case back
    case forward
    case toggleDevTools
    case selectTab(Int)
    case module(String)
    case openSettings
    case changeSetting(String)
    case togglePalette
    case openLocation
    case copyAddress
    case split(SplitAxis)
    case focusPane(Direction)
    case resizePane(Direction)
    case cyclePane(forward: Bool)
    case toggleFullscreen
    case cycleWindowSize
    case zoomPane
    case nextTab
    case previousTab
    case moveTab(forward: Bool)
    case duplicateTab
    case equalizePanes
    case reopenTab
    case zoomIn
    case zoomOut
    case resetZoom
    case startFind
    case findNext
    case findPrevious
    case find(String, backwards: Bool)
    case clearHistory
    case clearSiteData
    case pauseMedia
    case fillVideo
    case toggleReader
    case pictureInPicture
    case playbackSpeed(faster: Bool)
    case printPage
    case makeDefaultBrowser
    case reloadConfig
    case editKeyBindings
    case openSettingsSection(SettingsSection)
    case bookmarkPage
    case openBookmarks
    case saveBookmark(category: String)
    case removeBookmark
    case openBookmarkCategory(String)
    case editBookmarkCategory(String)
    case renameBookmarkCategory(from: String, to: String)
    case openDownloads
    case download(Int)
    case openDownloadedFile(Int)
    case revealDownload(Int)
    case cancelDownload(Int)
    case clearDownloads
    case openGuide
    case openPermissions
    case forgetPermission(String, CaptureDevice)

    var destroysData: Bool {
        self == .clearHistory || self == .clearSiteData
    }
}

public enum SettingsSection: Equatable, Sendable {
    case shortcuts
    case shortcutGroup(CommandGroup)

    public var parent: SettingsSection? {
        self == .shortcuts ? nil : .shortcuts
    }

    public func path(_ language: Language) -> String {
        switch self {
        case .shortcuts: Strings.path(Strings.settings, Strings.keyboardShortcuts)[language]
        case .shortcutGroup(let group): Strings.path(Strings.settings, Strings.keyboardShortcuts, group.title)[language]
        }
    }
}

public struct Setting: Equatable {
    public let id: String
    public let title: String
    public let value: String

    public init(id: String, title: String, value: String) {
        self.id = id
        self.title = title
        self.value = value
    }
}

public struct ModuleCommand: Equatable {
    public let id: String
    public let title: String
    public let shortcut: String

    public init(id: String, title: String, shortcut: String = "") {
        self.id = id
        self.title = title
        self.shortcut = shortcut
    }
}

public struct PaletteItem: Equatable {
    public let title: String
    public let shortcut: String
    public let action: PaletteAction
    private let otherNames: [String]

    public init(title: String, shortcut: String, action: PaletteAction, otherNames: [String] = []) {
        self.title = title
        self.shortcut = shortcut
        self.action = action
        self.otherNames = otherNames
    }

    init(_ command: Command, shortcut: String, action: PaletteAction, _ language: Language) {
        self.init(
            title: command.title[language],
            shortcut: shortcut,
            action: action,
            otherNames: [command.name, command.name.replacingOccurrences(of: "_", with: " ")] + Language.allCases.map { command.title[$0] }
        )
    }

    func matches(_ text: String) -> Bool {
        title.contains(folded: text) || text.count > 2 && otherNames.contains { $0.contains(folded: text, anchored: true) }
    }

    func matchesWords(of text: String) -> Bool {
        let words = text.split(whereSeparator: \.isWhitespace)
        return words.count > 1 && words.allSatisfy { title.contains(folded: $0) }
    }
}

private extension String {
    func contains(folded text: some StringProtocol, anchored: Bool = false) -> Bool {
        range(of: text, options: anchored ? [.caseInsensitive, .diacriticInsensitive, .anchored] : [.caseInsensitive, .diacriticInsensitive]) != nil
    }
}

public enum Palette {
    public static let visibleRows = 9

    public static func items(
        query: String,
        tabTitles: [String],
        activeTab: Int? = nil,
        moduleCommands: [ModuleCommand] = [],
        searchEngine: SearchEngine = .duckDuckGo,
        bindings: KeyBindings = KeyBindings(config: ""),
        history: History = History(),
        bookmarks: Bookmarks = Bookmarks(),
        language: Language
    ) -> [PaletteItem] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let commands = commands(tabTitles: tabTitles, activeTab: activeTab, moduleCommands: moduleCommands, bindings: bindings, language: language)
        guard !text.isEmpty, let url = AddressResolver.url(for: text, searchEngine: searchEngine) else { return commands }
        let found = commands.filter { $0.matches(text) }
        let loose = commands.filter { !$0.matches(text) && $0.matchesWords(of: text) }
        let risky = found.filter { $0.action.destroysData && !$0.title.contains(folded: text, anchored: true) }
        let matches = found.filter { !risky.contains($0) }
        let marked = Array(bookmarks.matches(for: text).prefix(5))
        let visited = history.matches(for: text)
        let unmarked: (HistoryEntry) -> Bool = { entry in !marked.contains { $0.url == entry.url } }
        let strong = visited.strong.filter(unmarked).map(item)
        let weak = visited.weak.filter(unmarked).map(item)
        let starred = marked.map { starredItem(for: $0, language) }
        let search = PaletteItem(
            title: Strings.search(text)[language],
            shortcut: "↵",
            action: .open(AddressResolver.searchURL(for: text, engine: searchEngine) ?? url)
        )
        if AddressResolver.isAddress(text) {
            let opening = PaletteItem(title: Strings.open(text)[language], shortcut: "↵", action: .open(url))
            let completions = visited.strong.filter { unmarked($0) && $0.completes(url) }.map(item)
            let inside = strong.filter { !completions.contains($0) }
            let searching = AddressResolver.hasScheme(text) ? [] : [search]
            return completions + [opening] + searching + inside + starred + matches + weak + loose + risky
        }
        let results = strong + starred + matches + weak
        let shown = min(results.count, visibleRows - 1)
        return results.prefix(shown) + [search] + results.dropFirst(shown) + loose + risky
    }

    public static func window(selected: Int, count: Int, size: Int) -> Range<Int> {
        let start = max(0, min(selected - size / 2, count - size))
        return start..<min(count, start + size)
    }

    public static func settingsItems(
        query: String,
        settings: [Setting],
        bindings: KeyBindings = KeyBindings(config: ""),
        section: SettingsSection? = nil,
        language: Language
    ) -> [PaletteItem] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let shortcut: (Command) -> PaletteItem = {
            PaletteItem($0, shortcut: bindings.label(for: $0.action), action: .editKeyBindings, language)
        }
        let shortcuts = Command.all.map(shortcut)
        switch section {
        case .shortcutGroup(let group):
            let items = Command.all.filter { $0.group == group }.map(shortcut)
            return text.isEmpty ? items : matching(items, text)
        case .shortcuts:
            let items = [PaletteItem(title: Strings.editKeyboardShortcuts[language], shortcut: "~/.config/nada/config", action: .editKeyBindings)]
                + CommandGroup.allCases.map {
                    PaletteItem(title: $0.title[language], shortcut: "›", action: .openSettingsSection(.shortcutGroup($0)))
                }
            return text.isEmpty ? items : matching(items + shortcuts, text)
        case nil:
            let root = settings.map { PaletteItem(title: $0.title, shortcut: $0.value, action: .changeSetting($0.id)) }
                + [PaletteItem(title: Strings.keyboardShortcuts[language], shortcut: "›", action: .openSettingsSection(.shortcuts))]
            return text.isEmpty ? root : matching(root + shortcuts, text)
        }
    }

    public static func configErrorItems(query: String, errors: [ConfigError], language: Language) -> [PaletteItem] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let items = errors.map { PaletteItem(title: $0.message(language), shortcut: "", action: .editKeyBindings) }
        return text.isEmpty ? items : matching(items, text)
    }

    public static func findItems(query: String, language: Language) -> [PaletteItem] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return [] }
        return [
            PaletteItem(title: Strings.nextMatch[language], shortcut: "↵", action: .find(text, backwards: false)),
            PaletteItem(title: Strings.previousMatch[language], shortcut: "", action: .find(text, backwards: true)),
        ]
    }

    public static func bookmarkSaveItems(query: String, bookmarks: Bookmarks, page: URL, language: Language) -> [PaletteItem] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let removal = bookmarks.bookmark(for: page).map {
            [PaletteItem(title: Strings.removeBookmark[language], shortcut: Bookmarks.displayName(of: $0.category, language), action: .removeBookmark)]
        } ?? []
        let categories = [Bookmarks.uncategorized] + bookmarks.categories.filter { $0 != Bookmarks.uncategorized }
        let choices = categories.map {
            PaletteItem(title: Bookmarks.displayName(of: $0, language), shortcut: "", action: .saveBookmark(category: $0))
        }
        guard !text.isEmpty else { return removal + choices }
        let exists = categories.contains {
            Bookmarks.displayName(of: $0, language).compare(text, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        }
        let creation = exists ? [] : [
            PaletteItem(title: Strings.createCategory(text)[language], shortcut: "↵", action: .saveBookmark(category: text)),
        ]
        return matching(removal + choices, text) + creation
    }

    public static func bookmarkItems(query: String, bookmarks: Bookmarks, category: String?, language: Language) -> [PaletteItem] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if let category {
            let items = bookmarks.items(in: category).map {
                PaletteItem(title: $0.title, shortcut: $0.url.host() ?? "", action: .open($0.url))
            } + [PaletteItem(title: Strings.renameCategory[language], shortcut: "›", action: .editBookmarkCategory(category))]
            return text.isEmpty ? items : matching(items, text)
        }
        guard text.isEmpty else { return bookmarks.matches(for: text).map { starredItem(for: $0, language) } }
        return bookmarks.categories.map {
            PaletteItem(
                title: Bookmarks.displayName(of: $0, language),
                shortcut: "\(bookmarks.items(in: $0).count) ›",
                action: .openBookmarkCategory($0)
            )
        }
    }

    public static func bookmarkRenameItems(query: String, category: String, language: Language) -> [PaletteItem] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let shown = Strings.uncategorized[language]
        let builtIn = text.compare(shown, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
        let name = builtIn ? Bookmarks.uncategorized : text
        guard !text.isEmpty, name != category else { return [] }
        return [PaletteItem(title: Strings.rename(to: text)[language], shortcut: "↵", action: .renameBookmarkCategory(from: category, to: name))]
    }

    public static func downloadItems(query: String, downloads: DownloadList, selected: Int?, language: Language) -> [PaletteItem] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        if let selected {
            switch downloads.items.first(where: { $0.id == selected })?.state {
            case .running:
                return [PaletteItem(title: Strings.cancelDownload[language], shortcut: "↵", action: .cancelDownload(selected))]
            case .finished:
                return [
                    PaletteItem(title: Strings.open[language], shortcut: "↵", action: .openDownloadedFile(selected)),
                    PaletteItem(title: Strings.showInFinder[language], shortcut: "", action: .revealDownload(selected)),
                ]
            default:
                return []
            }
        }
        let items = downloads.items.map { download in
            let state = switch download.state {
            case .running(let fraction): "\(Int(fraction * 100)) % ›"
            case .finished: Strings.downloadFinished[language]
            case .failed: Strings.downloadFailed[language]
            case .cancelled: Strings.downloadCancelled[language]
            }
            return PaletteItem(title: download.name, shortcut: state, action: .download(download.id))
        }
        let settled = downloads.items.count - downloads.running
        let clearing = settled == 0 ? [] : [PaletteItem(title: Strings.clearList[language], shortcut: "\(settled)", action: .clearDownloads)]
        return text.isEmpty ? items + clearing : matching(items + clearing, text)
    }

    public static func permissionItems(query: String, permissions: SitePermissions, language: Language) -> [PaletteItem] {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let items = permissions.all.map { permission in
            PaletteItem(
                title: permission.origin.hasPrefix("https://") ? String(permission.origin.dropFirst(8)) : permission.origin,
                shortcut: Strings.permissionState(permission.device, permission.decision)[language],
                action: .forgetPermission(permission.origin, permission.device)
            )
        }
        return text.isEmpty ? items : matching(items, text)
    }

    private static func starredItem(for bookmark: Bookmark, _ language: Language) -> PaletteItem {
        PaletteItem(title: bookmark.title, shortcut: "★ \(Bookmarks.displayName(of: bookmark.category, language))", action: .open(bookmark.url))
    }

    private static func item(for entry: HistoryEntry) -> PaletteItem {
        PaletteItem(
            title: entry.title.isEmpty ? entry.url.absoluteString : entry.title,
            shortcut: entry.url.host() ?? "",
            action: .open(entry.url)
        )
    }

    private static func matching(_ items: [PaletteItem], _ text: String) -> [PaletteItem] {
        items.filter { $0.matches(text) } + items.filter { !$0.matches(text) && $0.matchesWords(of: text) }
    }

    private static func commands(
        tabTitles: [String],
        activeTab: Int?,
        moduleCommands: [ModuleCommand],
        bindings: KeyBindings,
        language: Language
    ) -> [PaletteItem] {
        tabTitles.enumerated().filter { $0.offset != activeTab }.map { index, title in
            PaletteItem(title: Strings.goToTab(title)[language], shortcut: bindings.label(for: .selectTab(index)), action: .selectTab(index))
        } + Command.all.filter { command in
            switch command.action {
            case .selectTab, .focusPane, .resizePane, .cyclePane, .togglePalette: false
            default: true
            }
        }.map {
            PaletteItem($0, shortcut: bindings.label(for: $0.action), action: $0.action, language)
        } + moduleCommands.map {
            PaletteItem(title: $0.title, shortcut: $0.shortcut, action: .module($0.id))
        }
    }
}
