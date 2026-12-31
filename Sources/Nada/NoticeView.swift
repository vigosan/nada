import AppKit

final class NoticeView: NSVisualEffectView {
    private let label = Theme.label("", color: Theme.text, font: .systemFont(ofSize: 13))
    private var hiding: DispatchWorkItem?

    override init(frame: NSRect) {
        super.init(frame: frame)
        material = .menu
        blendingMode = .withinWindow
        state = .active
        wantsLayer = true
        layer?.cornerRadius = 10
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        isHidden = true
        addSubview(label)
        NSLayoutConstraint.activate([
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            label.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            label.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            label.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
        ])
        restyle()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        nil
    }

    var text: String? {
        isHidden ? nil : label.stringValue
    }

    func restyle() {
        layer?.borderColor = Theme.raised.cgColor
        label.textColor = Theme.text
    }

    func hide() {
        hiding?.cancel()
        isHidden = true
    }

    func show(_ text: String, for seconds: TimeInterval) {
        hiding?.cancel()
        label.stringValue = text
        isHidden = false
        window.map {
            NSAccessibility.post(element: $0, notification: .announcementRequested, userInfo: [
                .announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue,
            ])
        }
        let work = DispatchWorkItem { [weak self] in self?.hide() }
        hiding = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }
}
