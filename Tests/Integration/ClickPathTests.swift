import GestureCore
import GestureEngine
import XCTest
@testable import FourGesture

@MainActor
final class ClickPathTests: XCTestCase {
    func testThreeFingerClickFollowsItsBinding() async throws {
        let unbound = try await threeFingerClick(binding: nil)
        XCTAssertEqual(unbound.decision, .pass)
        XCTAssertTrue(unbound.harness.actions.calls.isEmpty)

        let converted = try await threeFingerClick(binding: .builtIn(.middleClick))
        XCTAssertEqual(converted.decision, .convert(.middle))
        XCTAssertTrue(converted.harness.actions.calls.isEmpty)

        let performed = try await threeFingerClick(binding: .builtIn(.missionControl))
        XCTAssertEqual(performed.decision, .suppress)
        XCTAssertEqual(performed.harness.actions.calls, [.send(.missionControl)])
        XCTAssertEqual(performed.harness.runtime.status.lastRecognizedGesture, .trackpad(.threeFingerClick))
    }

    func testClickSettlingADeferredFourFingerTapPassesAndRunsTheTap() async throws {
        var settings = GestureSettings.jitouchDefaults
        settings.trackpadBindings.global[.fourFingerTap] = GestureBinding(.builtIn(.missionControl))
        let harness = try IntegrationHarness(settings: settings)
        harness.script.landOneByOne(TouchFrameScript.fingersFromIndexToPinky, gap: 0.03)
        harness.script.lift([1, 2, 3])
        harness.script.hold(for: harness.script.frameInterval)
        await harness.play()
        XCTAssertTrue(harness.actions.calls.isEmpty)

        let decision = await harness.click(.right, after: 0.2)

        XCTAssertEqual(decision, .pass)
        XCTAssertEqual(harness.actions.calls, [.send(.missionControl)])
        XCTAssertEqual(harness.runtime.status.lastRecognizedGesture, .trackpad(.fourFingerTap))
    }

    func testPendingOneFixTapClaimsOnlyTheLeftButton() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.touchDown(1, at: .at(0.4, 0.5))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: .at(0.55, 0.5))
        harness.script.hold(for: 0.03)
        await harness.play()

        let rightDecision = await harness.click(.right)
        await harness.release(.right)
        let leftDecision = await harness.click(.left)
        await harness.release(.left)

        XCTAssertEqual(rightDecision, .pass)
        XCTAssertEqual(leftDecision, .suppress)
    }

    func testThreeFingerScrollSuppressionAppliesOnlyToContinuousScrolling() async throws {
        var settings = GestureSettings.jitouchDefaults
        settings.trackpadBindings.global[.threeSwipeUp] = GestureBinding(.builtIn(.missionControl))
        let harness = try IntegrationHarness(settings: settings)
        harness.script.touchDown(TouchFrameScript.threeFingers)
        await harness.play()

        XCTAssertEqual(harness.scroll(verticalDelta: 3), .suppress)
        XCTAssertEqual(harness.scroll(verticalDelta: 3, isContinuous: false), .pass)
    }

    private func threeFingerClick(binding: GestureAction?) async throws -> (harness: IntegrationHarness, decision: ClickDecision) {
        var settings = GestureSettings.jitouchDefaults
        settings.trackpadBindings.global[.threeFingerClick] = binding.map { GestureBinding($0) }
        let harness = try IntegrationHarness(settings: settings)
        harness.script.touchDown(TouchFrameScript.threeFingers)
        harness.script.hold(for: 0.03)
        await harness.play()
        let decision = await harness.click()
        await harness.release()
        harness.script.liftAll()
        await harness.play()
        return (harness, decision)
    }
}
