import Foundation

public struct Stamped<Value: Codable & Equatable & Sendable>: Codable, Equatable, Sendable {
    public var value: Value
    public var modified: Date

    public init(value: Value, modified: Date) {
        self.value = value
        self.modified = modified
    }
}

public struct SyncSnapshot: Equatable, Sendable {
    public var config: String
    public var themes: [String: String]
    public var bookmarks: [String: Bookmark]
    public var preferences: [String: String]
    public var extensions: Set<String>
    public var zoom: [String: Double]

    public init(
        config: String,
        themes: [String: String],
        bookmarks: [String: Bookmark],
        preferences: [String: String],
        extensions: Set<String>,
        zoom: [String: Double]
    ) {
        self.config = config
        self.themes = themes
        self.bookmarks = bookmarks
        self.preferences = preferences
        self.extensions = extensions
        self.zoom = zoom
    }
}

public struct SyncState: Codable, Equatable, Sendable {
    public var device: String
    public var config: Stamped<String>?
    public var themes: [String: Stamped<String?>] = [:]
    public var bookmarks: [String: Stamped<Bookmark?>] = [:]
    public var preferences: [String: Stamped<String>] = [:]
    public var extensions: [String: Stamped<Bool>] = [:]
    public var zoom: [String: Stamped<Double?>] = [:]
    public var history: [HistoryEntry] = []
    public var historyCleared: Date?

    public init(device: String) {
        self.device = device
    }
}

extension SyncState {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        device = try container.decodeIfPresent(String.self, forKey: .device) ?? ""
        config = try container.decodeIfPresent(Stamped<String>.self, forKey: .config)
        themes = try container.decodeIfPresent([String: Stamped<String?>].self, forKey: .themes) ?? [:]
        bookmarks = try container.decodeIfPresent([String: Stamped<Bookmark?>].self, forKey: .bookmarks) ?? [:]
        preferences = try container.decodeIfPresent([String: Stamped<String>].self, forKey: .preferences) ?? [:]
        extensions = try container.decodeIfPresent([String: Stamped<Bool>].self, forKey: .extensions) ?? [:]
        zoom = try container.decodeIfPresent([String: Stamped<Double?>].self, forKey: .zoom) ?? [:]
        history = try container.decodeIfPresent([HistoryEntry].self, forKey: .history) ?? []
        historyCleared = try container.decodeIfPresent(Date.self, forKey: .historyCleared)
    }
}

extension SyncState {
    public mutating func record(_ visits: [HistoryEntry], cleared: Date?, shared: Bool) {
        history = shared ? visits : []
        if shared { historyCleared = [historyCleared, cleared].compactMap { $0 }.max() }
    }
}

public enum Sync {
    public static let epoch = Date(timeIntervalSince1970: 0)

    public static func snapshot(of state: SyncState) -> SyncSnapshot {
        SyncSnapshot(
            config: state.config?.value ?? "",
            themes: state.themes.compactMapValues(\.value),
            bookmarks: state.bookmarks.compactMapValues(\.value),
            preferences: state.preferences.mapValues(\.value),
            extensions: Set(state.extensions.filter(\.value.value).keys),
            zoom: state.zoom.compactMapValues(\.value)
        )
    }

    public static func stamp(
        _ previous: SyncState,
        current: SyncSnapshot,
        defaults: SyncSnapshot,
        at now: Date,
        configModified: Date? = nil,
        themesModified: [String: Date] = [:]
    ) -> SyncState {
        let reference = snapshot(of: previous)
        var state = previous

        if let old = previous.config, old.value == current.config || Config.isTemplate(old.value) && Config.isTemplate(current.config) {
            state.config = old
        } else {
            let isNew = previous.config == nil
            let untouched = current.config == defaults.config || Config.isTemplate(current.config)
            state.config = Stamped(
                value: current.config,
                modified: isNew ? (untouched ? epoch : configModified ?? now) : now
            )
        }

        state.themes = stamp(
            previous.themes, reference: reference.themes, current: current.themes, defaults: defaults.themes, at: now,
            firstSeen: themesModified
        )
        state.bookmarks = stamp(
            previous.bookmarks, reference: reference.bookmarks, current: current.bookmarks, defaults: defaults.bookmarks, at: now
        )
        state.zoom = stamp(
            previous.zoom, reference: reference.zoom, current: current.zoom, defaults: defaults.zoom, at: now
        )

        let preferences = stamp(
            previous.preferences.mapValues { Stamped<String?>(value: $0.value, modified: $0.modified) },
            reference: reference.preferences,
            current: current.preferences,
            defaults: defaults.preferences,
            at: now
        )
        for (key, stamped) in preferences {
            if let value = stamped.value {
                state.preferences[key] = Stamped(value: value, modified: stamped.modified)
            }
        }

        let extensions = stamp(
            previous.extensions.mapValues { Stamped<Bool?>(value: $0.value ? true : nil, modified: $0.modified) },
            reference: Dictionary(uniqueKeysWithValues: reference.extensions.map { ($0, true) }),
            current: Dictionary(uniqueKeysWithValues: current.extensions.map { ($0, true) }),
            defaults: Dictionary(uniqueKeysWithValues: defaults.extensions.map { ($0, true) }),
            at: now
        )
        state.extensions = extensions.mapValues { Stamped(value: $0.value ?? false, modified: $0.modified) }

        return state
    }

    private static func stamp<Value: Codable & Equatable>(
        _ previous: [String: Stamped<Value?>],
        reference: [String: Value],
        current: [String: Value],
        defaults: [String: Value],
        at now: Date,
        firstSeen: [String: Date] = [:]
    ) -> [String: Stamped<Value?>] {
        var result = previous
        for (key, value) in current {
            if let known = reference[key] {
                if known != value {
                    result[key] = Stamped(value: value, modified: now)
                }
            } else {
                result[key] = Stamped(value: value, modified: defaults[key] == value ? epoch : firstSeen[key] ?? now)
            }
        }
        for key in reference.keys where current[key] == nil {
            result[key] = Stamped(value: nil, modified: now)
        }
        return result
    }
}

extension Sync {
    public static func merge(_ own: SyncState, with others: [SyncState]) -> SyncState {
        var result = own
        for other in others {
            result.config = newest(result.config, other.config)
            result.themes = merge(result.themes, other.themes)
            result.bookmarks = merge(result.bookmarks, other.bookmarks)
            result.preferences = merge(result.preferences, other.preferences)
            result.extensions = merge(result.extensions, other.extensions)
            result.zoom = merge(result.zoom, other.zoom)
            result.historyCleared = [result.historyCleared, other.historyCleared].compactMap { $0 }.max()
        }
        return result
    }

    public static func state(from file: Data) throws -> SyncState {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var state = try decoder.decode(SyncState.self, from: file)
        state.config = state.config.map { Stamped(value: Config.shared($0.value), modified: $0.modified) }
        return state
    }

    private static func newest<Value>(_ current: Stamped<Value>?, _ candidate: Stamped<Value>?) -> Stamped<Value>? {
        guard let candidate else { return current }
        guard let current else { return candidate }
        return candidate.modified > current.modified ? candidate : current
    }

    private static func merge<Value>(
        _ current: [String: Stamped<Value>], _ other: [String: Stamped<Value>]
    ) -> [String: Stamped<Value>] {
        current.merging(other) { newest($0, $1)! }
    }
}

extension Sync {
    public static func history(of states: [SyncState], cleared: Date?, capacity: Int = 5000) -> History {
        var byURL: [URL: HistoryEntry] = [:]
        for entry in states.flatMap(\.history) {
            guard var combined = byURL[entry.url] else {
                byURL[entry.url] = entry
                continue
            }
            combined.visits += entry.visits
            if entry.lastVisit > combined.lastVisit {
                combined.lastVisit = entry.lastVisit
                combined.title = entry.title
            }
            byURL[entry.url] = combined
        }
        let kept = byURL.values.filter { entry in cleared.map { entry.lastVisit > $0 } ?? true }
        return History(entries: Array(kept), capacity: capacity)
    }
}

extension Sync {
    public static func bookmarks(_ merged: [String: Stamped<Bookmark?>], keepingOrderOf local: [Bookmark]) -> [Bookmark] {
        let known = Set(local.map(\.url.absoluteString))
        let kept = local.compactMap { merged[$0.url.absoluteString]?.value }
        let added = merged
            .filter { !known.contains($0.key) }
            .compactMap { key, stamped in stamped.value.map { (stamped.modified, key, $0) } }
            .sorted { ($0.0, $0.1) < ($1.0, $1.1) }
            .map(\.2)
        return kept + added
    }
}

public struct ExtensionGap: Equatable, Sendable {
    public var missing: Set<String>
    public var leftover: Set<String>

    public init(missing: Set<String> = [], leftover: Set<String> = []) {
        self.missing = missing
        self.leftover = leftover
    }

    public init(wanted: Set<String>, installed: Set<String>) {
        missing = wanted.subtracting(installed)
        leftover = installed.subtracting(wanted)
    }

    public func present(installed: Set<String>) -> Set<String> {
        installed.union(missing).subtracting(leftover)
    }

    public func attempt(
        wanted: Set<String>, installed: Set<String>, retrying: Bool, declined: Set<String> = []
    ) -> Set<String> {
        wanted.subtracting((retrying ? declined : missing.union(declined)).subtracting(installed))
    }

    public func remaining(installed: Set<String>) -> ExtensionGap {
        ExtensionGap(missing: missing.subtracting(installed), leftover: leftover.intersection(installed))
    }
}

extension Sync {
    public static func otherDevices(in names: [String], own: String) -> [String] {
        names.filter { name in
            name.hasSuffix(".json") && UUID(uuidString: String(name.dropLast(5))) != nil && name != "\(own).json"
        }
    }
}

public enum SyncStatus: Equatable {
    case off, waiting, synced(Date), failed(String)
}

extension SyncStatus {
    public func label(now: Date, _ language: Language) -> String {
        switch self {
        case .off:
            return Strings.syncOff[language]
        case .waiting:
            return Strings.syncWaiting[language]
        case .synced(let date):
            return "iCloud · \(Self.ago(now.timeIntervalSince(date))[language])"
        case .failed(let message):
            return message
        }
    }

    private static func ago(_ seconds: TimeInterval) -> Text {
        switch seconds {
        case ..<60: return Strings.syncNow
        case ..<3600: return Strings.minutesAgo(Int(seconds) / 60)
        default: return Strings.hoursAgo(Int(seconds) / 3600)
        }
    }
}
