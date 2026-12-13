import GestureCore
import GestureEngine
import XCTest
@testable import FourGesture

@MainActor
final class ContinuousGesturePathTests: XCTestCase {
    private static let copy = KeyCombination(key: .character("c"), modifiers: .command)
    private static let nextTab = KeyCombination(key: .virtualKey(0x30), modifiers: .control)
    private static let hintDelay: TimeInterval = 0.35

    func testMoveResizeStartsTogglesAndEndsInOrder() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.enterWindowManipulation()
        harness.script.liftSlidingFinger()
        harness.script.tap(3, at: .at(0.55, 0.55))
        harness.script.liftAll()
        harness.script.wait(0.1)
        harness.script.tap(4, at: .at(0.5, 0.5))
        await harness.play()

        XCTAssertEqual(harness.effects.calls, [
            .beginWindowManipulation(.move),
            .changeWindowManipulationMode(.resize),
            .endWindowManipulation,
        ])
        XCTAssertTrue(harness.actions.calls.isEmpty)
    }

    func testClickDuringMoveResizeIsSwallowedAndEndsTheMode() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.enterWindowManipulation(slidingDown: false)
        harness.script.liftSlidingFinger()
        await harness.play()
        let decision = await harness.click()
        await harness.release()

        XCTAssertEqual(decision, .suppress)
        XCTAssertEqual(harness.effects.calls, [.beginWindowManipulation(.resize), .endWindowManipulation])
    }

    func testCancelFromWindowManipulatorIsAnsweredByTheEngine() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.enterWindowManipulation()
        harness.script.liftSlidingFinger()
        await harness.play()
        let cancel = try XCTUnwrap(harness.effects.cancelWindowManipulation)

        cancel()
        await harness.deliverPendingOutputs()
        XCTAssertEqual(harness.effects.calls, [.beginWindowManipulation(.move), .endWindowManipulation])

        let decision = await harness.click()
        await harness.release()
        harness.script.liftAll()
        harness.script.wait(0.1)
        harness.script.oneFixTap(tappingAt: .at(0.55, 0.5))
        await harness.play()
        XCTAssertEqual(decision, .pass)
        XCTAssertEqual(harness.effects.calls.count, 2)
        XCTAssertEqual(harness.actions.calls, [.postKeys(Self.nextTab)])
    }

    func testLeftSideScrollDrivesAutoScrollAndFiltersNativeScrolling() async throws {
        var settings = GestureSettings.jitouchDefaults
        settings.trackpadBindings.global[.leftSideScroll] = GestureBinding(.builtIn(.autoScroll))
        let harness = try IntegrationHarness(settings: settings)
        harness.script.touchDown(TouchFrameScript.leftEdgeFingers)
        harness.script.move(TouchFrameScript.leftEdgeFingers.mapValues { .at($0.x, $0.y + 0.2) }, over: 0.2)
        await harness.play()
        let sameDirection = harness.scroll(verticalDelta: 3)
        let opposite = harness.scroll(verticalDelta: -3)
        harness.script.liftAll()
        await harness.play()

        XCTAssertEqual(sameDirection, .pass)
        XCTAssertEqual(opposite, .suppress)
        XCTAssertEqual(harness.scroll(verticalDelta: -3), .pass)
        let calls = harness.effects.calls
        XCTAssertEqual(calls.first, .beginAutoScroll(.left))
        XCTAssertEqual(calls.last, .endAutoScroll)
        let pixels = calls.dropFirst().dropLast().compactMap { call -> Double? in
            guard case .autoScroll(let verticalPixels) = call else {
                return nil
            }
            return verticalPixels
        }
        XCTAssertEqual(pixels.count, calls.count - 2)
        XCTAssertGreaterThan(pixels.count, 5)
        XCTAssertTrue(pixels.allSatisfy { $0 > 0 })
    }

    func testTwoFingerDrawingIsPresentedAndRunsTheCharacterAction() async throws {
        let harness = try IntegrationHarness(settings: Self.drawingSettings(oneFinger: false))
        harness.script.drawUpwardStrokeWithTwoFingers()
        await harness.play()

        let presented = harness.effects.calls.compactMap { call -> CharacterDrawingEvent? in
            guard case .present(let event) = call else {
                return nil
            }
            return event
        }
        XCTAssertEqual(presented.count, harness.effects.calls.count)
        guard case .began(.twoFinger, let path) = presented.first else {
            return XCTFail("Expected two-finger began first, got \(presented)")
        }
        XCTAssertFalse(path.isEmpty)
        XCTAssertTrue(presented.dropFirst().dropLast().allSatisfy { event in
            if case .extended = event { true } else { false }
        })
        XCTAssertEqual(presented.last, .ended(.up))
        XCTAssertEqual(harness.actions.calls, [.postKeys(Self.copy)])
        XCTAssertEqual(harness.runtime.status.lastRecognizedGesture, .character(.up))
    }

    func testDrawingHintArrivesThroughTheDeadline() async throws {
        let harness = try IntegrationHarness(settings: Self.drawingSettings(oneFinger: false))
        harness.script.drawUpwardStrokeWithTwoFingers(liftsAtEnd: false)
        await harness.play()
        await harness.advance(by: Self.hintDelay)

        XCTAssertEqual(harness.effects.calls.last, .present(.hinted(.up)))
        XCTAssertTrue(harness.actions.calls.isEmpty)
    }

    func testOneFingerDrawingHidesTheCursorBeforeTheFingerMovesIt() async throws {
        let harness = try IntegrationHarness(settings: Self.drawingSettings(oneFinger: true))
        harness.script.startOneFingerDrawing()
        await harness.play()
        XCTAssertEqual(harness.effects.calls, [
            .saveCursor,
            .present(.began(.oneFinger, path: [])),
            .hideCursor,
            .present(.extended(TouchFrameScript.drawingStart)),
        ])

        harness.script.drawUpwardStrokeWithOneFinger()
        await harness.play()
        XCTAssertEqual(harness.effects.calls.suffix(2), [.restoreCursor, .present(.ended(.up))])
        XCTAssertEqual(harness.actions.calls, [.postKeys(Self.copy)])
    }

    func testUnboundCharacterEndsTheDrawingWithoutAction() async throws {
        var settings = Self.drawingSettings(oneFinger: false)
        settings.characterBindings.global[.up] = nil
        let harness = try IntegrationHarness(settings: settings)
        harness.script.drawUpwardStrokeWithTwoFingers()
        await harness.play()

        XCTAssertEqual(harness.effects.calls.last, .present(.ended(.up)))
        XCTAssertTrue(harness.actions.calls.isEmpty)
        XCTAssertNil(harness.runtime.status.lastRecognizedGesture)
    }

    private static func drawingSettings(oneFinger: Bool) -> GestureSettings {
        var settings = GestureSettings.jitouchDefaults
        settings.characterRecognition.isEnabled = true
        settings.characterRecognition.isOneFingerDrawingEnabled = oneFinger
        return settings
    }
}
