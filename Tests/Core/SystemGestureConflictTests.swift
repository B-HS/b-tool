import GestureCore
import XCTest
@testable import FourGesture

final class SystemGestureConflictTests: XCTestCase {
    private static let allSystemGestures = Set(SystemTrackpadGesture.allCases)

    func testJitouchDefaultBindingsConflictWithThreeFingerLookUpAndThreeFingerDrag() {
        let conflicts = SystemTrackpadPreferences.conflicts(
            settings: .jitouchDefaults,
            enabledSystemGestures: Self.allSystemGestures
        )

        XCTAssertEqual(conflicts, [
            SystemGestureConflict(systemGesture: .threeFingerTapLookUp, gestures: [.threeFingerTap]),
            SystemGestureConflict(systemGesture: .threeFingerDrag, gestures: [.oneFixTwoSlideDown, .oneFixPressTwoSlideDown]),
        ])
    }

    func testDisabledSystemGesturesAreNotReported() {
        let conflicts = SystemTrackpadPreferences.conflicts(
            settings: .jitouchDefaults,
            enabledSystemGestures: Self.allSystemGestures.subtracting([.threeFingerTapLookUp, .threeFingerDrag])
        )

        XCTAssertTrue(conflicts.isEmpty)
    }

    func testThreeFingerDragConflictsWithGesturesThatSeeItsMouseDown() {
        var settings = GestureSettings.jitouchDefaults
        settings.trackpadBindings.global[.threeFingerClick] = GestureBinding(.builtIn(.middleClick))
        settings.trackpadBindings.global[.twoFixOneSlideLeft] = GestureBinding(.builtIn(.previousTab))
        settings.trackpadBindings.global[.threeFingerPinchIn] = GestureBinding(.builtIn(.zoom))

        let conflicts = SystemTrackpadPreferences.conflicts(settings: settings, enabledSystemGestures: [.threeFingerDrag])

        XCTAssertEqual(conflicts, [
            SystemGestureConflict(systemGesture: .threeFingerDrag, gestures: [
                .oneFixTwoSlideDown, .oneFixPressTwoSlideDown, .twoFixOneSlideLeft, .threeFingerClick, .threeFingerPinchIn,
            ]),
        ])
    }

    func testSwipeBindingsConflictWithMatchingSystemSwipes() {
        var settings = GestureSettings.jitouchDefaults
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
            SystemGestureConflict(systemGesture: .threeFingerDrag, gestures: [.oneFixTwoSlideDown, .oneFixPressTwoSlideDown, .threeSwipeLeft]),
            SystemGestureConflict(systemGesture: .threeFingerHorizontalSwipe, gestures: [.threeSwipeLeft]),
            SystemGestureConflict(systemGesture: .fourFingerVerticalSwipe, gestures: [.fourSwipeUp]),
        ])
    }

    func testVerticalSwipesConflictWithThumbAndThreeFingerPinchAndSpread() {
        var settings = GestureSettings.defaults
        settings.trackpadBindings.global[.threeSwipeDown] = GestureBinding(.builtIn(.closeTab))
        settings.trackpadBindings.global[.fourSwipeUp] = GestureBinding(.builtIn(.missionControl))

        let conflicts = SystemTrackpadPreferences.conflicts(
            settings: settings,
            enabledSystemGestures: [.fourFingerPinch, .fiveFingerPinch]
        )

        XCTAssertEqual(conflicts, [
            SystemGestureConflict(systemGesture: .fourFingerPinch, gestures: [.threeSwipeDown]),
            SystemGestureConflict(systemGesture: .fiveFingerPinch, gestures: [.fourSwipeUp]),
        ])
    }

    func testBindingsWithoutEffectDoNotConflict() {
        var settings = GestureSettings.jitouchDefaults
        settings.trackpadBindings.global[.threeFingerTap] = GestureBinding(.builtIn(.middleClick), isEnabled: false)
        settings.trackpadBindings.global[.threeSwipeUp] = GestureBinding(GestureAction.none)
        settings.trackpadBindings.global[.rightSideScroll] = GestureBinding(.builtIn(.nextTab))
        settings.trackpadBindings.global[.oneFixTwoSlideDown] = nil
        settings.trackpadBindings.global[.oneFixPressTwoSlideDown] = GestureBinding(.builtIn(.quit), isEnabled: false)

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
        var settings = GestureSettings.jitouchDefaults
        settings.isTrackpadEnabled = false

        XCTAssertTrue(SystemTrackpadPreferences.conflicts(settings: settings, enabledSystemGestures: Self.allSystemGestures).isEmpty)
    }
}
