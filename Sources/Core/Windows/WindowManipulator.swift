import CoreGraphics
import Foundation
import GestureCore
import OSLog

@MainActor
final class WindowManipulator: WindowManipulationPerforming {
    private struct Session {
        var mode: WindowManipulationMode
        var frame: CGRect
        var reference: CGPoint
        var lastCursor: CGPoint
        let cancel: @MainActor () -> Void
    }

    private static let trackingInterval = Duration.milliseconds(16)

    private let windows: any ManipulatedWindowAccessing
    private let input: any SyntheticInputPosting
    private let presenter: any GestureFeedbackPresenting
    private let isAccessibilityTrusted: @MainActor () -> Bool
    private var session: Session?
    private var trackingTask: Task<Void, Never>?

    init(
        windows: any ManipulatedWindowAccessing,
        input: any SyntheticInputPosting,
        presenter: any GestureFeedbackPresenting,
        isAccessibilityTrusted: @escaping @MainActor () -> Bool
    ) {
        self.windows = windows
        self.input = input
        self.presenter = presenter
        self.isAccessibilityTrusted = isAccessibilityTrusted
    }

    func beginWindowManipulation(_ mode: WindowManipulationMode, cancel: @escaping @MainActor () -> Void) {
        finish()
        guard isAccessibilityTrusted() else {
            presenter.presentActionFailure(ActionFailure.accessibilityPermissionMissing.message)
            cancel()
            return
        }
        let cursor = windows.cursorLocation
        guard let frame = windows.grabWindowUnderCursor(for: mode) else {
            Logger.coreWindows.coreLog(.info, "no window under the cursor accepts \(mode.rawValue)")
            cancel()
            return
        }
        session = Session(mode: mode, frame: frame, reference: cursor, lastCursor: cursor, cancel: cancel)
        presenter.showWindowManipulation(mode, at: windows.indicatorLocation(forCursorAt: cursor))
        trackingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.trackingInterval)
                guard let self, !Task.isCancelled else {
                    return
                }
                self.followCursor()
            }
        }
    }

    func changeWindowManipulationMode(to mode: WindowManipulationMode) {
        guard let current = session else {
            return
        }
        guard windows.canManipulateGrabbedWindow(in: mode), let frame = windows.grabbedWindowFrame else {
            abort()
            return
        }
        let cursor = windows.cursorLocation
        session = Session(mode: mode, frame: frame, reference: cursor, lastCursor: cursor, cancel: current.cancel)
        presenter.showWindowManipulation(mode, at: windows.indicatorLocation(forCursorAt: cursor))
    }

    func endWindowManipulation() {
        finish()
    }

    func followCursor() {
        guard var updated = session else {
            return
        }
        let cursor = windows.cursorLocation
        guard cursor != updated.lastCursor else {
            return
        }
        switch updated.mode {
        case .move:
            let origin = WindowManipulationGeometry.movedOrigin(
                startFrame: updated.frame,
                startCursor: updated.reference,
                cursor: cursor
            )
            guard windows.moveGrabbedWindow(to: origin) else {
                abort()
                return
            }
            updated.lastCursor = cursor
        case .resize:
            let step = WindowManipulationGeometry.resizeStep(frame: updated.frame, reference: updated.reference, cursor: cursor)
            guard let size = windows.resizeGrabbedWindow(to: step.size) else {
                abort()
                return
            }
            if let correction = step.cursorCorrection {
                input.moveCursor(to: correction)
            }
            updated.frame.size = size
            updated.reference = step.reference
            updated.lastCursor = step.reference
        }
        session = updated
        presenter.moveWindowManipulationIndicator(to: windows.indicatorLocation(forCursorAt: updated.lastCursor))
    }

    private func abort() {
        let cancel = session?.cancel
        Logger.coreWindows.coreLog(.info, "window manipulation stopped because the window refused a change")
        finish()
        cancel?()
    }

    private func finish() {
        trackingTask?.cancel()
        trackingTask = nil
        guard session != nil else {
            return
        }
        session = nil
        windows.releaseGrabbedWindow()
        presenter.hideWindowManipulation()
    }
}
