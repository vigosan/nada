import AppKit
import NadaCore

final class TabStripView: NSView {
    struct Item: Equatable {
        let title: String
        let detail: String
    }

    var onSelect: (Int) -> Void = { _ in }
    var onMore: () -> Void = {}
    private let captionLabel = Theme.label("", color: Theme.accent, font: .systemFont(ofSize: 12, weight: .medium))
    var caption = "" {
        didSet {
            captionLabel.stringValue = caption
            needsLayout = true
        }
    }

    private static let gap: CGFloat = 2
    private var tabs: [Item] = []
    private var active: Int?
    private var rows: [RowView] = []
    private var drawn: TabStrip?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 14
        layer?.backgroundColor = Theme.bar.cgColor
        captionLabel.translatesAutoresizingMaskIntoConstraints = true
        addSubview(captionLabel)
        setAccessibilityElement(true)
        setAccessibilityRole(.tabGroup)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func restyle() {
        layer?.backgroundColor = Theme.bar.cgColor
        captionLabel.textColor = Theme.accent
        redraw()
    }

    func update(tabs: [Item], active: Int?) {
        guard self.tabs != tabs || self.active != active else { return }
        self.tabs = tabs
        self.active = active
        redraw()
    }

    private func redraw() {
        drawn = nil
        needsLayout = true
    }

    override func layout() {
        super.layout()
        captionLabel.sizeToFit()
        captionLabel.setFrameOrigin(NSPoint(x: 12, y: (bounds.height - captionLabel.frame.height) / 2))
        let start = caption.isEmpty ? 0 : captionLabel.frame.maxX
        let strip = TabStrip(count: tabs.count, active: active, width: max(0, bounds.width - start - Self.gap))
        if strip != drawn { draw(strip) }
        var x = start + Self.gap
        for (row, width) in zip(rows, strip.widths + [TabStrip.summaryWidth]) {
            row.frame = NSRect(x: x, y: Self.gap, width: max(0, width - Self.gap), height: bounds.height - 2 * Self.gap)
            x += width
        }
    }

    private func draw(_ strip: TabStrip) {
        rows.forEach { $0.removeFromSuperview() }
        rows = strip.visible.map { index in
            let tab = tabs[index]
            let row = row(tab.title, shortcut: index < 9 && strip.showsShortcuts ? "⌘\(index + 1)" : "", selected: index == active)
            row.toolTip = tab.detail.isEmpty ? tab.title : "\(tab.title)\n\(tab.detail)"
            row.onPress = { [weak self] in self?.onSelect(index) }
            row.setAccessibilityRole(.radioButton)
            row.setAccessibilitySubrole(.tabButtonSubrole)
            row.setAccessibilityLabel(tab.title)
            row.setAccessibilityValue(index == active)
            return row
        }
        if strip.hidden > 0 {
            let more = row("+\(strip.hidden)", shortcut: "", selected: false)
            more.setAccessibilityLabel(Strings.moreTabs(strip.hidden)[appLanguage])
            more.toolTip = Strings.moreTabs(strip.hidden)[appLanguage]
            more.onPress = { [weak self] in self?.onMore() }
            rows.append(more)
        }
        rows.forEach(addSubview)
        drawn = strip
    }

    private func row(_ title: String, shortcut: String, selected: Bool) -> RowView {
        let row = Theme.row(title: title, shortcut: shortcut, highlighted: selected, font: .systemFont(ofSize: 12), inset: 10)
        row.layer?.cornerRadius = 12
        return row
    }
}
