import AppKit

final class CursorOverlayPanel: NSPanel {
    let overlay: CursorOverlayView

    init(contentRect: NSRect) {
        overlay = CursorOverlayView(frame: NSRect(origin: .zero, size: contentRect.size))
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .screenSaver
        ignoresMouseEvents = true
        isMovableByWindowBackground = false
        isMovable = false
        hidesOnDeactivate = false
        animationBehavior = .none
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle,
        ]
        contentView = overlay
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}
