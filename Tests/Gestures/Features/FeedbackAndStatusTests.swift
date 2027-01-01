import GestureCore
import XCTest
@testable import BTool

final class FeedbackAndStatusTests: XCTestCase {
    private static let permissionMessage = "permission"
    private static let otherMessage = "other"

    func testSameFailureMessageIsShownOnceWithinTheRepeatInterval() {
        var throttle = ActionFailureNoticeThrottle()
        let interval = ActionFailureNoticeThrottle.repeatInterval

        XCTAssertTrue(throttle.shouldPresent(Self.permissionMessage, at: 100))
        XCTAssertFalse(throttle.shouldPresent(Self.permissionMessage, at: 100 + interval / 2))
        XCTAssertTrue(throttle.shouldPresent(Self.otherMessage, at: 100 + interval / 2))
        XCTAssertTrue(throttle.shouldPresent(Self.permissionMessage, at: 100 + interval / 2))
        XCTAssertTrue(throttle.shouldPresent(Self.permissionMessage, at: 100 + interval * 2))
    }

    func testActivityStatusPriority() {
        let running = GestureRuntimeStatus(
            availability: .available,
            devices: [],
            isRunning: true,
            isEventTapActive: true,
            lastRecognizedGesture: nil
        )
        var settings = GestureSettings.defaults

        XCTAssertEqual(status(settings, running, .granted), .active)
        XCTAssertEqual(status(settings, running, .notGranted), .accessibilityRequired)
        XCTAssertEqual(status(settings, withAvailability(running, .noTrackpad), .notGranted), .noTrackpad)
        XCTAssertEqual(
            status(settings, withAvailability(running, .frameworkUnavailable(missingSymbols: ["MTDeviceStart"])), .granted),
            .multitouchUnavailable
        )
        XCTAssertEqual(status(settings, withAvailability(running, .framesNotReceived), .granted), .framesNotReceived)

        settings.isTrackpadEnabled = false
        XCTAssertEqual(status(settings, running, .granted), .trackpadGesturesOff)

        settings.isEnabled = false
        XCTAssertEqual(status(settings, withAvailability(running, .noTrackpad), .notGranted), .turnedOff)
    }

    func testTouchActivityCountsContactsPerDevice() {
        var activity = TouchActivity()
        XCTAssertFalse(activity.hasReceivedFrames)

        activity.record(frame(device: 1, phases: [.touching, .makeTouch, .hoverInRange]))
        activity.record(frame(device: 2, phases: [.breakTouch]))
        XCTAssertTrue(activity.hasReceivedFrames)
        XCTAssertEqual(activity.fingerCount, 3)

        activity.record(frame(device: 1, phases: []))
        XCTAssertEqual(activity.fingerCount, 1)
    }

    private func status(
        _ settings: GestureSettings,
        _ runtimeStatus: GestureRuntimeStatus,
        _ permission: AccessibilityPermissionState
    ) -> GestureActivityStatus {
        GestureActivityStatus(isRunning: true, settings: settings, runtimeStatus: runtimeStatus, permissionState: permission)
    }

    private func withAvailability(_ status: GestureRuntimeStatus, _ availability: MultitouchAvailability) -> GestureRuntimeStatus {
        var changed = status
        changed.availability = availability
        return changed
    }

    private func frame(device: UInt64, phases: [TouchPhase]) -> TouchFrame {
        TouchFrame(
            deviceID: TouchDeviceID(rawValue: device),
            timestamp: 0,
            sequenceNumber: 0,
            surface: nil,
            contacts: phases.enumerated().map { index, phase in
                TouchContact(id: index, phase: phase, position: TouchPoint(x: 0.5, y: 0.5))
            }
        )
    }
}
