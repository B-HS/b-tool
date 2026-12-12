import AppKit
import GestureCore
import SwiftUI

@MainActor
final class GestureFeedbackOverlay: GestureFeedbackPresenting {
    private static let indicatorCursorOffset: CGFloat = 18
    private static let noticeTopMargin: CGFloat = 48
    private static let noticeDuration = Duration.seconds(4)
    private static let unrecognizedHint = "?"

    var showsStrokes: @MainActor () -> Bool = { true }

    private var drawing: CharacterDrawingOverlayView?
    private var noticeThrottle = ActionFailureNoticeThrottle()
    private var noticeHideTask: Task<Void, Never>?
    private lazy var drawingView = NSHostingView(rootView: CharacterDrawingOverlayView(path: [], showsStrokes: true))
    private lazy var drawingPanel = Self.makePanel(contentView: drawingView)
    private lazy var indicatorView = NSHostingView(rootView: WindowManipulationIndicatorView(mode: .move))
    private lazy var indicatorPanel = Self.makePanel(contentView: indicatorView)
    private lazy var noticeController = Self.makeNoticeController()
    private lazy var noticePanel = Self.makePanel(contentView: noticeController.view)

    func present(_ event: CharacterDrawingEvent) {
        switch event {
        case .began(_, let path):
            showDrawing(CharacterDrawingOverlayView(path: path, showsStrokes: showsStrokes()))
        case .extended(let point):
            updateDrawing { $0.path.append(point) }
        case .hinted(let character):
            updateDrawing { $0.hint = character?.displayName ?? Self.unrecognizedHint }
        case .hintCleared:
            updateDrawing { $0.hint = nil }
        case .ended, .cancelled:
            drawing = nil
            drawingPanel.orderOut(nil)
        }
    }

    func showWindowManipulation(_ mode: WindowManipulationMode, at location: CGPoint) {
        indicatorView.rootView = WindowManipulationIndicatorView(mode: mode)
        indicatorPanel.setFrame(NSRect(origin: indicatorOrigin(for: location), size: WindowManipulationIndicatorView.size), display: true)
        indicatorPanel.orderFrontRegardless()
    }

    func moveWindowManipulationIndicator(to location: CGPoint) {
        indicatorPanel.setFrameOrigin(indicatorOrigin(for: location))
    }

    func hideWindowManipulation() {
        indicatorPanel.orderOut(nil)
    }

    func presentActionFailure(_ message: String) {
        guard noticeThrottle.shouldPresent(message, at: ProcessInfo.processInfo.systemUptime),
              let screen = Self.screen(containing: NSEvent.mouseLocation) else {
            return
        }
        noticeController.rootView = ActionFailureNoticeView(message: message)
        let size = noticeController.sizeThatFits(
            in: CGSize(width: ActionFailureNoticeView.maximumWidth, height: .greatestFiniteMagnitude)
        )
        let visibleFrame = screen.visibleFrame
        let origin = NSPoint(x: visibleFrame.midX - size.width / 2, y: visibleFrame.maxY - Self.noticeTopMargin - size.height)
        noticePanel.setFrame(NSRect(origin: origin, size: size), display: true)
        noticePanel.orderFrontRegardless()
        noticeHideTask?.cancel()
        noticeHideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.noticeDuration)
            guard let self, !Task.isCancelled else {
                return
            }
            self.noticePanel.orderOut(nil)
        }
    }

    private func showDrawing(_ overlay: CharacterDrawingOverlayView) {
        guard let screen = Self.screen(containing: NSEvent.mouseLocation) else {
            return
        }
        drawing = overlay
        drawingView.rootView = overlay
        let size = CharacterDrawingOverlayView.size
        let visibleFrame = screen.visibleFrame
        let origin = NSPoint(x: visibleFrame.midX - size.width / 2, y: visibleFrame.midY - size.height / 2)
        drawingPanel.setFrame(NSRect(origin: origin, size: size), display: true)
        drawingPanel.orderFrontRegardless()
    }

    private func updateDrawing(_ change: (inout CharacterDrawingOverlayView) -> Void) {
        guard var overlay = drawing else {
            return
        }
        change(&overlay)
        drawing = overlay
        drawingView.rootView = overlay
    }

    private func indicatorOrigin(for location: CGPoint) -> NSPoint {
        NSPoint(
            x: location.x + Self.indicatorCursorOffset,
            y: location.y - Self.indicatorCursorOffset - WindowManipulationIndicatorView.size.height
        )
    }

    private static func screen(containing location: NSPoint) -> NSScreen? {
        NSScreen.screens.first { NSMouseInRect(location, $0.frame, false) } ?? NSScreen.main
    }

    private static func makeNoticeController() -> NSHostingController<ActionFailureNoticeView> {
        let controller = NSHostingController(rootView: ActionFailureNoticeView(message: ""))
        controller.sizingOptions = []
        return controller
    }

    private static func makePanel(contentView: NSView) -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.animationBehavior = .none
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.contentView = contentView
        return panel
    }
}
