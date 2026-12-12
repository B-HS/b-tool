import GestureCore
import XCTest
@testable import FourGesture

final class SystemGestureConflictTests: XCTestCase {
    private static let allSystemGestures = Set(SystemTrackpadGesture.allCases)

    func testDefaultBindingsConflictOnlyWithThreeFingerLookUp() {
        let conflicts = SystemTrackpadPreferences.conflicts(
            settings: .defaults,
            enabledSystemGestures: Self.allSystemGestures
        )

        XCTAssertEqual(conflicts, [SystemGestureConflict(systemGesture: .threeFingerTapLookUp, gestures: [.threeFingerTap])])
    }

    func testDisabledSystemGesturesAreNotReported() {
        let conflicts = SystemTrackpadPreferences.conflicts(
            settings: .defaults,
            enabledSystemGestures: Self.allSystemGestures.subtracting([.threeFingerTapLookUp])
        )

        XCTAssertTrue(conflicts.isEmpty)
    }

    func testSwipeBindingsConflictWithMatchingSystemSwipes() {
        var settings = GestureSettings.defaults
        settings.trackpadBindings.global[.threeSwipeLeft] = GestureBinding(.builtIn(.nextTab))
        settings.trackpadBindings.applications = [
            ApplicationGestureBindings(
                application: ApplicationIdentity(bundleIdentifier: "com.example.editor", displayName: "Editor"),
                bindings: [.fourSwipeUp: GestureBinding(.builtIn(.missionControl))]
            ),
        ]

        let conflicts = SystemTrackpadPreferences.conflicts(
            settings: settings,
            enabledSystemGestures: [.threeFingerDrag, .threeFingerHorizontalSwipe, .fourFingerVerticalSwipe]
        )

        XCTAssertEqual(conflicts, [
            SystemGestureConflict(systemGesture: .threeFingerDrag, gestures: [.threeSwipeLeft]),
            SystemGestureConflict(systemGesture: .threeFingerHorizontalSwipe, gestures: [.threeSwipeLeft]),
            SystemGestureConflict(systemGesture: .fourFingerVerticalSwipe, gestures: [.fourSwipeUp]),
        ])
    }

    func testBindingsWithoutEffectDoNotConflict() {
        var settings = GestureSettings.defaults
        settings.trackpadBindings.global[.threeFingerTap] = GestureBinding(.builtIn(.middleClick), isEnabled: false)
        settings.trackpadBindings.global[.threeSwipeUp] = GestureBinding(GestureAction.none)
        settings.trackpadBindings.global[.rightSideScroll] = GestureBinding(.builtIn(.nextTab))

        let conflicts = SystemTrackpadPreferences.conflicts(
            settings: settings,
            enabledSystemGestures: Self.allSystemGestures
        )

        XCTAssertTrue(conflicts.isEmpty)
    }

    func testRightSideScrollConflictsWithNotificationCenterSwipe() {
        var settings = GestureSettings.defaults
        settings.trackpadBindings.global[.rightSideScroll] = GestureBinding(.builtIn(.autoScroll))

        let conflicts = SystemTrackpadPreferences.conflicts(
            settings: settings,
            enabledSystemGestures: [.twoFingerRightEdgeSwipe]
        )

        XCTAssertEqual(conflicts, [SystemGestureConflict(systemGesture: .twoFingerRightEdgeSwipe, gestures: [.rightSideScroll])])
    }

    func testInactiveRecognitionHasNoConflicts() {
        var settings = GestureSettings.defaults
        settings.isTrackpadEnabled = false

        XCTAssertTrue(SystemTrackpadPreferences.conflicts(settings: settings, enabledSystemGestures: Self.allSystemGestures).isEmpty)
    }
}
