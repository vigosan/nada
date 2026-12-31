import AppKit
import NadaCore

private final class DividerView: NSView {
    var divider: PaneDivider?
    var onDrag: (PaneDivider, NSEvent) -> Void = { _, _ in }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: divider?.axis == .vertical ? .resizeUpDown : .resizeLeftRight)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    override func mouseDown(with event: NSEvent) {}

    override func mouseDragged(with event: NSEvent) {
        divider.map { onDrag($0, event) }
    }
}

final class PanesView: NSView {
    private static let grabWidth: CGFloat = 5

    var onMoveDivider: (PaneDivider, CGPoint) -> Void = { _, _ in }
    private var panes: [(view: NSView, frame: CGRect)] = []
    private var dividerViews: [DividerView] = []

    override var isFlipped: Bool {
        true
    }

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = Theme.divider.cgColor
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func restyle() {
        layer?.backgroundColor = Theme.divider.cgColor
    }

    func show(_ panes: [(view: NSView, frame: CGRect)], dividers: [PaneDivider]) {
        for view in subviews where !(view is DividerView) && !panes.contains(where: { $0.view === view }) {
            view.removeFromSuperview()
        }
        for pane in panes where pane.view.superview !== self {
            addSubview(pane.view, positioned: .below, relativeTo: dividerViews.first)
        }
        while dividerViews.count > dividers.count { dividerViews.removeLast().removeFromSuperview() }
        while dividerViews.count < dividers.count {
            let view = DividerView()
            view.onDrag = { [weak self] in self?.drag($0, $1) }
            dividerViews.append(view)
            addSubview(view)
        }
        for (view, divider) in zip(dividerViews, dividers) { view.divider = divider }
        self.panes = panes
        needsLayout = true
    }

    private func drag(_ divider: PaneDivider, _ event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        onMoveDivider(divider, CGPoint(x: point.x / bounds.width, y: point.y / bounds.height))
    }

    override func layout() {
        super.layout()
        for pane in panes {
            let dividerRight: CGFloat = pane.frame.maxX < 0.999 ? 1 : 0
            let dividerBottom: CGFloat = pane.frame.maxY < 0.999 ? 1 : 0
            pane.view.frame = CGRect(
                x: (pane.frame.minX * bounds.width).rounded(),
                y: (pane.frame.minY * bounds.height).rounded(),
                width: (pane.frame.width * bounds.width).rounded() - dividerRight,
                height: (pane.frame.height * bounds.height).rounded() - dividerBottom
            )
        }
        for view in dividerViews {
            guard let divider = view.divider else { continue }
            let margin = (Self.grabWidth - 1) / 2
            let line = divider.line
            view.frame = divider.axis == .horizontal
                ? CGRect(x: (line.minX * bounds.width).rounded() - 1 - margin, y: line.minY * bounds.height, width: Self.grabWidth, height: line.height * bounds.height)
                : CGRect(x: line.minX * bounds.width, y: (line.minY * bounds.height).rounded() - 1 - margin, width: line.width * bounds.width, height: Self.grabWidth)
            window?.invalidateCursorRects(for: view)
        }
    }
}
