import AppKit
import SwiftUI

final class LockWindow: NSWindow {
    init(screen: NSScreen, content: NSView) {
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        self.setFrame(screen.frame, display: false)
        self.level = NSWindow.Level(rawValue: Int(CGShieldingWindowLevel()))
        self.backgroundColor = .black
        self.isOpaque = true
        self.hasShadow = false
        self.acceptsMouseMovedEvents = false
        self.isReleasedWhenClosed = false
        self.collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        self.contentView = content
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

final class BlackoutView: NSView {
    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.cgColor
    }
    required init?(coder: NSCoder) { nil }
    override var acceptsFirstResponder: Bool { false }
}
