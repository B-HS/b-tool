import AppKit

enum BrandMark {
    private static let side: CGFloat = 18
    private static let stem = CGRect(x: 6, y: 4.5, width: 1.5, height: 9)
    private static let bowl = CGRect(x: 6.75, y: 5.25, width: 4.5, height: 4)
    private static let frame = CGRect(x: 2, y: 2, width: 14, height: 14)
    private static let notch = CGRect(x: 11, y: 11, width: 7, height: 7)
    private static let badge = CGRect(x: 12.5, y: 12.5, width: 4, height: 4)

    static func menuBarImage(needsAttention: Bool) -> NSImage {
        NSImage(size: NSSize(width: side, height: side), flipped: false) { _ in
            NSColor.black.set()
            let outline = NSBezierPath(rect: frame.insetBy(dx: 0.625, dy: 0.625))
            outline.lineWidth = 1.25
            outline.stroke()
            NSBezierPath(rect: stem).fill()
            let loop = NSBezierPath(rect: bowl)
            loop.lineWidth = 1.5
            loop.stroke()
            if needsAttention {
                NSGraphicsContext.current?.compositingOperation = .clear
                NSBezierPath(rect: notch).fill()
                NSGraphicsContext.current?.compositingOperation = .sourceOver
                NSBezierPath(rect: badge).fill()
            }
            return true
        }
    }
}
