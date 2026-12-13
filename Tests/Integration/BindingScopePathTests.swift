import GestureCore
import GestureEngine
import XCTest
@testable import FourGesture

@MainActor
final class BindingScopePathTests: XCTestCase {
    private static let editor = ApplicationIdentity(bundleIdentifier: "com.example.editor", displayName: "Editor")
    private static let editorUnderCursor = CursorApplication(bundleIdentifier: "com.example.editor", isOverFinderScrollArea: false)
    private static let otherApplicationUnderCursor = CursorApplication(
        bundleIdentifier: "com.example.other",
        isOverFinderScrollArea: false
    )
    private static let pauseBetweenGestures: TimeInterval = 0.5
    private static let refresh = KeyCombination(key: .character("r"), modifiers: .command)
    private static let nextTab = KeyCombination(key: .virtualKey(0x30), modifiers: .control)

    func testApplicationBindingWinsOverGlobalBindingOnlyUnderItsApplication() async throws {
        var settings = GestureSettings.jitouchDefaults
        settings.trackpadBindings.applications = [
            ApplicationGestureBindings(
                application: Self.editor,
                bindings: [
                    .oneFixRightTap: GestureBinding(.builtIn(.refresh)),
                    .threeSwipeUp: GestureBinding(.builtIn(.missionControl)),
                ]
            ),
        ]
        let harness = try IntegrationHarness(settings: settings, cursorApplication: Self.editorUnderCursor)

        harness.script.oneFixTap(tappingAt: .at(0.55, 0.5))
        harness.script.wait(Self.pauseBetweenGestures)
        threeFingerSwipeUp(&harness.script)
        await harness.play()
        XCTAssertEqual(harness.actions.calls, [
            .activateWindowUnderCursor,
            .postKeys(Self.refresh),
            .send(.missionControl),
        ])

        harness.effects.cursorApplication = Self.otherApplicationUnderCursor
        harness.script.wait(Self.pauseBetweenGestures)
        harness.script.oneFixTap(tappingAt: .at(0.55, 0.5))
        harness.script.wait(Self.pauseBetweenGestures)
        threeFingerSwipeUp(&harness.script)
        await harness.play()
        XCTAssertEqual(harness.actions.calls.dropFirst(3), [.postKeys(Self.nextTab)])
    }

    func testApplicationReachedByPointingAppliesFromTheFirstFrameOfTheNextTouch() async throws {
        var settings = GestureSettings.jitouchDefaults
        settings.trackpadBindings.applications = [
            ApplicationGestureBindings(
                application: Self.editor,
                bindings: [.leftSideScroll: GestureBinding(.builtIn(.autoScroll))]
            ),
        ]
        let harness = try IntegrationHarness(settings: settings, cursorApplication: Self.otherApplicationUnderCursor)
        harness.script.touchDown(1, at: .at(0.5, 0.5))
        await harness.play()
        harness.effects.cursorApplication = Self.editorUnderCursor
        harness.script.move(1, to: .at(0.6, 0.6), over: 0.1)
        harness.script.liftAll()
        harness.script.wait(Self.pauseBetweenGestures)
        harness.script.touchDown(TouchFrameScript.leftEdgeFingers)
        harness.script.move(TouchFrameScript.leftEdgeFingers.mapValues { .at($0.x, $0.y + 0.2) }, over: 0.2)
        harness.script.liftAll()
        await harness.play()

        XCTAssertEqual(harness.effects.calls.first, .beginAutoScroll(.left))
        XCTAssertEqual(harness.effects.calls.last, .endAutoScroll)
    }

    func testApplicationUnassignedGesturesHideGlobalBindings() async throws {
        var settings = GestureSettings.jitouchDefaults
        settings.trackpadBindings.global[.threeFingerClick] = GestureBinding(.builtIn(.missionControl))
        settings.trackpadBindings.applications = [
            ApplicationGestureBindings(
                application: Self.editor,
                bindings: [.oneFixRightTap: GestureBinding(.builtIn(.refresh))],
                unassignedGestures: UnassignedGesturesEntry()
            ),
        ]
        let harness = try IntegrationHarness(settings: settings, cursorApplication: Self.editorUnderCursor)

        harness.script.threeFingerTap()
        harness.script.wait(Self.pauseBetweenGestures)
        harness.script.touchDown(TouchFrameScript.threeFingers)
        await harness.play()
        let clickDecision = await harness.click()
        await harness.release()
        harness.script.liftAll()
        harness.script.wait(Self.pauseBetweenGestures)
        harness.script.enterWindowManipulation()
        harness.script.liftSlidingFinger()
        harness.script.liftAll()
        harness.script.wait(Self.pauseBetweenGestures)
        harness.script.oneFixTap(tappingAt: .at(0.55, 0.5))
        await harness.play()

        XCTAssertEqual(clickDecision, .pass)
        XCTAssertTrue(harness.effects.calls.isEmpty)
        XCTAssertEqual(harness.actions.calls, [.activateWindowUnderCursor, .postKeys(Self.refresh)])
    }

    func testTurningEverythingOffProducesNoRequests() async throws {
        var settings = Self.settingsBindingEveryExercisedGesture
        settings.isEnabled = false
        let harness = try await exerciseEveryGesture(with: settings)
        XCTAssertTrue(harness.effects.calls.isEmpty, "\(harness.effects.calls)")
    }

    func testTurningTheTrackpadOffProducesNoRequests() async throws {
        var settings = Self.settingsBindingEveryExercisedGesture
        settings.isTrackpadEnabled = false
        let harness = try await exerciseEveryGesture(with: settings)
        XCTAssertTrue(harness.effects.calls.isEmpty, "\(harness.effects.calls)")
    }

    func testTurningEveryBindingOffLeavesOnlyDrawingFeedback() async throws {
        var settings = Self.settingsBindingEveryExercisedGesture
        settings.trackpadBindings.global = settings.trackpadBindings.global.mapValues { binding in
            GestureBinding(binding.action, isEnabled: false)
        }
        settings.characterBindings.global = settings.characterBindings.global.mapValues { binding in
            GestureBinding(binding.action, isEnabled: false)
        }
        let harness = try await exerciseEveryGesture(with: settings)
        XCTAssertTrue(harness.effects.calls.allSatisfy { call in
            if case .present = call { true } else { false }
        }, "\(harness.effects.calls)")
        XCTAssertEqual(harness.effects.calls.last, .present(.ended(.up)))
    }

    func testTurningEverythingOffEndsAContinuousGestureInProgress() async throws {
        let harness = try IntegrationHarness(settings: Self.settingsBindingEveryExercisedGesture)
        harness.script.enterWindowManipulation()
        harness.script.liftSlidingFinger()
        await harness.play()
        var settings = Self.settingsBindingEveryExercisedGesture
        settings.isEnabled = false
        await harness.apply(settings)

        XCTAssertEqual(harness.effects.calls, [.beginWindowManipulation(.move), .endWindowManipulation])
    }

    private static var settingsBindingEveryExercisedGesture: GestureSettings {
        var settings = GestureSettings.jitouchDefaults
        settings.trackpadBindings.global[.threeFingerClick] = GestureBinding(.builtIn(.missionControl))
        settings.trackpadBindings.global[.leftSideScroll] = GestureBinding(.builtIn(.autoScroll))
        settings.characterRecognition.isEnabled = true
        return settings
    }

    private func exerciseEveryGesture(with settings: GestureSettings) async throws -> IntegrationHarness {
        let harness = try IntegrationHarness(settings: settings, cursorApplication: Self.editorUnderCursor)
        harness.script.oneFixTap(tappingAt: .at(0.55, 0.5))
        harness.script.wait(Self.pauseBetweenGestures)
        harness.script.threeFingerTap()
        harness.script.wait(Self.pauseBetweenGestures)
        harness.script.enterWindowManipulation()
        harness.script.liftSlidingFinger()
        harness.script.liftAll()
        harness.script.wait(Self.pauseBetweenGestures)
        harness.script.touchDown(TouchFrameScript.leftEdgeFingers)
        harness.script.move(TouchFrameScript.leftEdgeFingers.mapValues { .at($0.x, $0.y + 0.2) }, over: 0.2)
        harness.script.liftAll()
        harness.script.wait(Self.pauseBetweenGestures)
        harness.script.drawUpwardStrokeWithTwoFingers()
        harness.script.wait(Self.pauseBetweenGestures)
        harness.script.touchDown(TouchFrameScript.threeFingers)
        await harness.play()
        let clickDecision = await harness.click()
        await harness.release()
        harness.script.liftAll()
        await harness.play()

        XCTAssertEqual(clickDecision, .pass)
        XCTAssertTrue(harness.actions.calls.isEmpty, "\(harness.actions.calls)")
        XCTAssertNil(harness.runtime.status.lastRecognizedGesture)
        return harness
    }

    private func threeFingerSwipeUp(_ script: inout TouchFrameScript) {
        script.touchDown(TouchFrameScript.threeFingers)
        script.move(TouchFrameScript.threeFingers.mapValues { .at($0.x, $0.y + 0.15) }, over: 0.15)
        script.liftAll()
    }
}
