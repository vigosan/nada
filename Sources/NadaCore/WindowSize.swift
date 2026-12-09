import CoreGraphics

public enum WindowSize {
    private static let fractions = [2.0 / 3.0, 3.0 / 4.0, 1.0]

    public static func next(after frame: CGRect, in screen: CGRect) -> CGRect {
        let sizes = fractions.map { CGSize(width: screen.width * $0, height: screen.height * $0) }
        let current = sizes.firstIndex { abs($0.width - frame.width) < 1 && abs($0.height - frame.height) < 1 }
        let size = sizes[current.map { ($0 + 1) % sizes.count } ?? 0]
        return CGRect(
            x: screen.midX - size.width / 2,
            y: screen.midY - size.height / 2,
            width: size.width,
            height: size.height
        )
    }
}
