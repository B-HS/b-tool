import CoreGraphics
import GestureCore
import XCTest
@testable import FourGesture

@MainActor
final class WindowManipulatorTests: XCTestCase {
    private static let windowFrame = CGRect(x: 100, y: 100, width: 400, height: 300)
    private static let startCursor = CGPoint(x: 300, y: 200)

    func testMoveFollowsTheCursorFromTheStartFrame() {
        let (manipulator, window, recorder) = makeManipulator()

        manipulator.beginWindowManipulation(.move) { recorder.recordCancel() }
        window.cursorLocation = CGPoint(x: 330, y: 180)
        manipulator.followCursor()
        manipulator.followCursor()
        window.cursorLocation = CGPoint(x: 280, y: 260)
        manipulator.followCursor()

        XCTAssertEqual(window.moves, [CGPoint(x: 130, y: 80), CGPoint(x: 80, y: 160)])
        XCTAssertEqual(recorder.calls, [
            .showWindowManipulation(.move, indicator(Self.startCursor)),
            .moveWindowManipulationIndicator(indicator(CGPoint(x: 330, y: 180))),
            .moveWindowManipulationIndicator(indicator(CGPoint(x: 280, y: 260))),
        ])
    }

    func testResizeGrowsFromTheAcceptedSizeAndKeepsTheCursorInsideTheWindow() {
        let (manipulator, window, recorder) = makeManipulator()
        window.minimumSize = CGSize(width: 250, height: 0)

        manipulator.beginWindowManipulation(.resize) { recorder.recordCancel() }
        window.cursorLocation = CGPoint(x: 320, y: 230)
        manipulator.followCursor()
        window.cursorLocation = CGPoint(x: 90, y: 240)
        manipulator.followCursor()
        window.cursorLocation = CGPoint(x: 133, y: 250)
        manipulator.followCursor()

        XCTAssertEqual(window.resizes, [
            CGSize(width: 420, height: 330),
            CGSize(width: 203, height: 340),
            CGSize(width: 280, height: 350),
        ])
        XCTAssertTrue(recorder.calls.contains(.moveCursor(CGPoint(x: 103, y: 240))))
        XCTAssertFalse(recorder.calls.contains(.cancelWindowManipulation))
    }

    func testModeChangeRestartsFromTheCurrentFrameAndCursor() {
        let (manipulator, window, recorder) = makeManipulator()

        manipulator.beginWindowManipulation(.resize) { recorder.recordCancel() }
        window.cursorLocation = CGPoint(x: 350, y: 250)
        manipulator.followCursor()
        manipulator.changeWindowManipulationMode(to: .move)
        window.cursorLocation = CGPoint(x: 360, y: 240)
        manipulator.followCursor()

        XCTAssertEqual(window.resizes, [CGSize(width: 450, height: 350)])
        XCTAssertEqual(window.moves, [CGPoint(x: 110, y: 90)])
        XCTAssertTrue(recorder.calls.contains(.showWindowManipulation(.move, indicator(CGPoint(x: 350, y: 250)))))
    }

    func testMissingWindowCancelsWithoutShowingTheIndicator() {
        let (manipulator, window, recorder) = makeManipulator()
        window.windowFrame = nil

        manipulator.beginWindowManipulation(.move) { recorder.recordCancel() }

        XCTAssertEqual(recorder.calls, [.cancelWindowManipulation])
    }

    func testMissingPermissionIsPresentedAndCancels() {
        let (manipulator, window, recorder) = makeManipulator(isAccessibilityTrusted: false)

        manipulator.beginWindowManipulation(.move) { recorder.recordCancel() }

        XCTAssertFalse(window.isGrabbed)
        XCTAssertEqual(recorder.calls, [
            .presentActionFailure(ActionFailure.accessibilityPermissionMissing.message),
            .cancelWindowManipulation,
        ])
    }

    func testRefusedResizeHidesTheIndicatorAndCancels() {
        let (manipulator, window, recorder) = makeManipulator()

        manipulator.beginWindowManipulation(.resize) { recorder.recordCancel() }
        window.refusesChanges = true
        window.cursorLocation = CGPoint(x: 320, y: 230)
        manipulator.followCursor()
        manipulator.endWindowManipulation()

        XCTAssertFalse(window.isGrabbed)
        XCTAssertEqual(recorder.calls, [
            .showWindowManipulation(.resize, indicator(Self.startCursor)),
            .hideWindowManipulation,
            .cancelWindowManipulation,
        ])
    }

    func testModeChangeToAnUnsupportedModeCancels() {
        let (manipulator, window, recorder) = makeManipulator()
        window.manipulableModes = [.resize]

        manipulator.beginWindowManipulation(.resize) { recorder.recordCancel() }
        manipulator.changeWindowManipulationMode(to: .move)

        XCTAssertEqual(recorder.calls, [
            .showWindowManipulation(.resize, indicator(Self.startCursor)),
            .hideWindowManipulation,
            .cancelWindowManipulation,
        ])
    }

    func testEventsWithoutABeganManipulationAreIgnored() {
        let (manipulator, window, recorder) = makeManipulator()

        manipulator.changeWindowManipulationMode(to: .resize)
        window.cursorLocation = CGPoint(x: 330, y: 180)
        manipulator.followCursor()
        manipulator.endWindowManipulation()

        XCTAssertTrue(recorder.calls.isEmpty)
        XCTAssertTrue(window.moves.isEmpty)
    }

    func testEndHidesTheIndicatorOnce() {
        let (manipulator, window, recorder) = makeManipulator()

        manipulator.beginWindowManipulation(.move) { recorder.recordCancel() }
        manipulator.endWindowManipulation()
        manipulator.endWindowManipulation()

        XCTAssertFalse(window.isGrabbed)
        XCTAssertEqual(recorder.calls, [.showWindowManipulation(.move, indicator(Self.startCursor)), .hideWindowManipulation])
    }

    private func indicator(_ location: CGPoint) -> CGPoint {
        ScreenCoordinates.appKitPoint(fromDisplayPoint: location, primaryScreenHeight: RecordingManipulatedWindow.primaryScreenHeight)
    }

    private func makeManipulator(
        isAccessibilityTrusted: Bool = true
    ) -> (WindowManipulator, RecordingManipulatedWindow, RecordingActionEffects) {
        let window = RecordingManipulatedWindow()
        window.windowFrame = Self.windowFrame
        window.cursorLocation = Self.startCursor
        let recorder = RecordingActionEffects()
        let manipulator = WindowManipulator(
            windows: window,
            input: recorder,
            presenter: recorder,
            isAccessibilityTrusted: { isAccessibilityTrusted }
        )
        return (manipulator, window, recorder)
    }
}
