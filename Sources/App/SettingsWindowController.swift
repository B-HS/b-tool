import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private static let contentSize = NSSize(width: 940, height: 660)
    private static let minimumSize = NSSize(width: 860, height: 560)
    private static let frameName = "b-tool.settings"
    private static let firstButtonInset: CGFloat = 14
    private static let buttonSpacing: CGFloat = 20

    private let hub: ToolHub
    private var window: NSWindow?

    init(hub: ToolHub) {
        self.hub = hub
    }

    func show() {
        let window = loadWindow()
        hub.privacy.refresh()
        hub.corners.refresh()
        NSApplication.shared.activate(ignoringOtherApps: true)
        if !window.isVisible {
            window.makeFirstResponder(nil)
        }
        window.makeKeyAndOrderFront(nil)
        placeWindowButtons()
    }

    func loadWindow() -> NSWindow {
        if let window {
            return window
        }
        let controller = NSHostingController(rootView: SettingsView().hubEnvironment(hub))
        controller.sizingOptions = []
        let window = NSWindow(contentViewController: controller)
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        window.title = String(localized: "b-tool 설정")
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isReleasedWhenClosed = false
        window.contentMinSize = Self.minimumSize
        window.setContentSize(Self.contentSize)
        window.center()
        window.setFrameAutosaveName(Self.frameName)
        window.delegate = self
        self.window = window
        placeWindowButtons()
        return window
    }

    func windowDidResize(_ notification: Notification) {
        placeWindowButtons()
    }

    func windowDidBecomeKey(_ notification: Notification) {
        hub.privacy.refresh()
        hub.corners.refresh()
        hub.launchAtLogin.refresh()
        placeWindowButtons()
    }

    func windowWillClose(_ notification: Notification) {
        hub.hotkeys.setRecording(false)
        hub.sound.store.flush()
    }

    private func placeWindowButtons() {
        guard let window else {
            return
        }
        let buttons = [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton].compactMap(window.standardWindowButton)
        guard let container = buttons.first?.superview?.superview else {
            return
        }
        container.frame = NSRect(
            x: 0,
            y: window.frame.height - Metric.header,
            width: window.frame.width,
            height: Metric.header
        )
        for (index, button) in buttons.enumerated() {
            button.setFrameOrigin(NSPoint(
                x: Self.firstButtonInset + CGFloat(index) * Self.buttonSpacing,
                y: (Metric.header - button.frame.height) / 2
            ))
        }
    }
}
