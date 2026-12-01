import Foundation

public struct Stamped<Value: Codable & Equatable>: Codable, Equatable {
    public var value: Value
    public var modified: Date

    public init(value: Value, modified: Date) {
        self.value = value
        self.modified = modified
    }
}

public struct SyncSnapshot: Equatable {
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

public struct SyncState: Codable, Equatable {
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

    public static func stamp(_ previous: SyncState, current: SyncSnapshot, defaults: SyncSnapshot, at now: Date) -> SyncState {
        let reference = snapshot(of: previous)
        var state = previous

        if let old = previous.config, old.value == current.config {
            state.config = old
        } else {
            let isNew = previous.config == nil
            state.config = Stamped(
                value: current.config,
                modified: isNew && current.config == defaults.config ? epoch : now
            )
        }

        state.themes = stamp(
            previous.themes, reference: reference.themes, current: current.themes, defaults: defaults.themes, at: now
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
        at now: Date
    ) -> [String: Stamped<Value?>] {
        var result = previous
        for (key, value) in current {
            if let known = reference[key] {
                if known != value {
                    result[key] = Stamped(value: value, modified: now)
                }
            } else {
                result[key] = Stamped(value: value, modified: defaults[key] == value ? epoch : now)
            }
        }
        for key in reference.keys where current[key] == nil {
            result[key] = Stamped(value: nil, modified: now)
        }
        return result
    }
}
