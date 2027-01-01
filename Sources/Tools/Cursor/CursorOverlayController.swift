import AppKit

@MainActor
final class CursorOverlayController {
    private static let fadeDuration = 0.12
    private static let mouseEvents: NSEvent.EventTypeMask = [
        .mouseMoved, .leftMouseDragged, .rightMouseDragged, .otherMouseDragged,
    ]

    private let settings: CursorSettings
    private var panels: [CGDirectDisplayID: CursorOverlayPanel] = [:]
    private var monitors: [Any] = []
    private var screenTask: Task<Void, Never>?
    private(set) var isVisible = false

    init(settings: CursorSettings) {
        self.settings = settings
    }

    func show() {
        guard !isVisible else {
            return
        }
        isVisible = true
        rebuildPanels()
        trackMouse()
        screenTask = Task { [weak self] in
            let changes = NotificationCenter.default.notifications(named: NSApplication.didChangeScreenParametersNotification)
            for await _ in changes.map({ _ in () }) {
                self?.rebuildPanels()
            }
        }
    }

    func hide() {
        guard isVisible else {
            return
        }
        isVisible = false
        screenTask?.cancel()
        screenTask = nil
        monitors.forEach(NSEvent.removeMonitor)
        monitors = []
        let closing = Array(panels.values)
        panels = [:]
        fade(closing, to: 0) {
            closing.forEach { $0.orderOut(nil) }
        }
    }

    private func rebuildPanels() {
        let screens = settings.coversAllScreens ? NSScreen.screens : [cursorScreen].compactMap { $0 }
        let identifiers = Set(screens.map(\.displayIdentifier))
        for (identifier, panel) in panels where !identifiers.contains(identifier) {
            panel.orderOut(nil)
            panels[identifier] = nil
        }
        let pattern = settings.pattern
        for screen in screens {
            let panel = panels[screen.displayIdentifier] ?? makePanel(for: screen)
            panels[screen.displayIdentifier] = panel
            panel.setFrame(screen.frame, display: true)
            panel.overlay.apply(
                color: settings.color,
                opacity: settings.opacity,
                image: pattern,
                useImage: settings.usesPattern
            )
        }
        updateCursor()
    }

    private func makePanel(for screen: NSScreen) -> CursorOverlayPanel {
        let panel = CursorOverlayPanel(contentRect: screen.frame)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        fade([panel], to: 1)
        return panel
    }

    private func fade(_ panels: [CursorOverlayPanel], to alpha: CGFloat, completion: @escaping @MainActor () -> Void = {}) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            panels.forEach { $0.alphaValue = alpha }
            completion()
            return
        }
        NSAnimationContext.runAnimationGroup { context in
            context.duration = Self.fadeDuration
            panels.forEach { $0.animator().alphaValue = alpha }
        } completionHandler: {
            MainActor.assumeIsolated(completion)
        }
    }

    private func trackMouse() {
        let global = NSEvent.addGlobalMonitorForEvents(matching: Self.mouseEvents) { [weak self] _ in
            self?.updateCursor()
        }
        let local = NSEvent.addLocalMonitorForEvents(matching: Self.mouseEvents) { [weak self] event in
            self?.updateCursor()
            return event
        }
        monitors = [global, local].compactMap { $0 }
    }

    private var cursorScreen: NSScreen? {
        let location = NSEvent.mouseLocation
        return NSScreen.screens.first { NSMouseInRect(location, $0.frame, false) }
    }

    private func updateCursor() {
        if !settings.coversAllScreens, let cursorScreen, panels[cursorScreen.displayIdentifier] == nil {
            rebuildPanels()
            return
        }
        let location = NSEvent.mouseLocation
        for panel in panels.values {
            let origin = panel.frame.origin
            panel.overlay.update(
                cursorPoint: CGPoint(x: location.x - origin.x, y: location.y - origin.y),
                radius: settings.radius
            )
        }
    }
}

extension NSScreen {
    var displayIdentifier: CGDirectDisplayID {
        let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        return number?.uint32Value ?? 0
    }
}
