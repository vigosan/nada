import Foundation

public enum GuideStep: Int, CaseIterable, Sendable {
    case palette
    case split
    case open
    case hint
    case back
    case close
}

public struct GuideFacts: Equatable, Sendable {
    public var paletteOpen: Bool
    public var paneCount: Int
    public var practiceHasPage: Bool
    public var hintsShown: Bool
    public var hintUsed: Bool
    public var guideFocused: Bool

    public init(
        paletteOpen: Bool = false,
        paneCount: Int = 1,
        practiceHasPage: Bool = false,
        hintsShown: Bool = false,
        hintUsed: Bool = false,
        guideFocused: Bool = true
    ) {
        self.paletteOpen = paletteOpen
        self.paneCount = paneCount
        self.practiceHasPage = practiceHasPage
        self.hintsShown = hintsShown
        self.hintUsed = hintUsed
        self.guideFocused = guideFocused
    }
}

public struct Guide: Equatable, Sendable {
    private let steps: [GuideStep]
    private var usedPalette = false
    private var usedHint = false
    private var cameBack = false
    public private(set) var step: GuideStep
    public private(set) var hintsShown = false

    public init(steps: [GuideStep]) {
        self.steps = steps
        step = steps.first ?? .close
    }

    public mutating func observe(_ facts: GuideFacts) {
        usedPalette = usedPalette || facts.paletteOpen || facts.paneCount > 1
        usedHint = usedHint || facts.hintUsed
        hintsShown = facts.hintsShown
        step = next(facts)
        if step == .back, facts.guideFocused {
            cameBack = true
            step = next(facts)
        }
    }

    private func next(_ facts: GuideFacts) -> GuideStep {
        steps.first { !isDone($0, facts) } ?? .close
    }

    private func isDone(_ step: GuideStep, _ facts: GuideFacts) -> Bool {
        switch step {
        case .palette: usedPalette
        case .split: facts.paneCount > 1
        case .open: facts.paneCount > 1 && facts.practiceHasPage
        case .hint: usedHint
        case .back: cameBack
        case .close: false
        }
    }
}

public struct GuideKey: Equatable, Sendable {
    public let step: GuideStep
    public let keys: String
}

extension Guide {
    public static func keys(bindings: KeyBindings, vimKeys: Bool, split: SplitAxis) -> [GuideKey] {
        let labels: [(GuideStep, String)] = [
            (.palette, bindings.label(for: .togglePalette)),
            (.split, bindings.label(for: .split(.horizontal))),
            (.open, "↵"),
            (.hint, vimKeys ? "f" : ""),
            (.back, bindings.label(for: .focusPane(split == .horizontal ? .left : .up))),
            (.close, bindings.label(for: .closeTab)),
        ]
        let splits = !labels[1].1.isEmpty
        return labels
            .filter { step, keys in step == .close || !keys.isEmpty && (splits || step == .palette) }
            .map { GuideKey(step: $0.0, keys: $0.1) }
    }

    public static func showsOnLaunch(shown: Bool, hasSession: Bool, hasHistory: Bool, isPrivate: Bool) -> Bool {
        !shown && !hasSession && !hasHistory && !isPrivate
    }
}
