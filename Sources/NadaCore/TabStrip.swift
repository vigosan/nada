public struct TabStrip: Equatable, Sendable {
    public static let activeWidth = 200.0
    public static let tabWidth = 72.0
    public static let summaryWidth = 54.0
    private static let widthForShortcut = 140.0

    public let visible: Range<Int>
    public let hidden: Int
    public let widths: [Double]

    public init(count: Int, active: Int?, width: Double) {
        guard count > 0 else {
            (visible, hidden, widths) = (0..<0, 0, [])
            return
        }
        let chosen = active ?? 0
        let fits = Self.activeWidth + Double(count - 1) * Self.tabWidth <= width
        let room = fits ? width : max(0, width - Self.summaryWidth)
        let shown = fits ? count : max(1, min(count - 1, 1 + Int(max(0, room - Self.activeWidth) / Self.tabWidth)))
        let start = min(max(0, chosen - shown / 2), count - shown)
        visible = start..<(start + shown)
        hidden = count - shown
        let equal = room / Double(shown)
        let activeWidth = shown == 1 ? room : max(equal, Self.activeWidth)
        let others = shown == 1 ? 0 : (room - activeWidth) / Double(shown - 1)
        widths = visible.map { $0 == chosen ? activeWidth : others }
    }

    public var showsShortcuts: Bool {
        widths.allSatisfy { $0 >= Self.widthForShortcut }
    }
}
