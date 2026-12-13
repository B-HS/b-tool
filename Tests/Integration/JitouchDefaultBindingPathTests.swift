import CoreGraphics
import GestureCore
import GestureEngine
import XCTest
@testable import FourGesture

@MainActor
final class JitouchDefaultBindingPathTests: XCTestCase {
    private static let tabKey: CGKeyCode = 0x30

    func testEveryJitouchDefaultTrackpadBindingIsCoveredHere() {
        XCTAssertEqual(Set(GestureBindingTable<TrackpadGesture>.jitouchDefaults.global.keys), [
            .oneFixLeftTap, .oneFixRightTap, .oneFixOneSlide, .oneFixTwoSlideDown, .oneFixPressTwoSlideDown,
            .twoFixIndexDoubleTap, .threeFingerTap, .pinkyToIndex, .indexToPinky,
        ])
    }

    func testOneFixLeftTapSelectsPreviousTab() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.oneFixTap(tappingAt: .at(0.25, 0.5))
        await harness.play()

        XCTAssertEqual(harness.actions.calls, [.postKeys(KeyCombination(key: .virtualKey(Self.tabKey), modifiers: [.control, .shift]))])
        XCTAssertEqual(harness.runtime.status.lastRecognizedGesture, .trackpad(.oneFixLeftTap))
    }

    func testOneFixRightTapSelectsNextTab() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.oneFixTap(tappingAt: .at(0.55, 0.5))
        await harness.play()

        XCTAssertEqual(harness.actions.calls, [.postKeys(KeyCombination(key: .virtualKey(Self.tabKey), modifiers: .control))])
        XCTAssertEqual(harness.runtime.status.lastRecognizedGesture, .trackpad(.oneFixRightTap))
    }

    func testOneFixOneSlideRequestsWindowMove() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.enterWindowManipulation()
        harness.script.liftSlidingFinger()
        await harness.play()

        XCTAssertEqual(harness.effects.calls, [.beginWindowManipulation(.move)])
        XCTAssertTrue(harness.actions.calls.isEmpty)
    }

    func testOneFixTwoSlideDownClosesTabUnderCursor() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.placeTwoSlideFingers()
        harness.script.slideTwoFingersDown()
        harness.script.liftAll()
        await harness.play()

        XCTAssertEqual(harness.actions.calls, [.activateWindowUnderCursor, .postKeys(command("w"))])
        XCTAssertEqual(harness.runtime.status.lastRecognizedGesture, .trackpad(.oneFixTwoSlideDown))
    }

    func testOneFixPressTwoSlideDownQuitsAndReleasesTheHeldButton() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.placeTwoSlideFingers()
        await harness.play()
        let decision = await harness.click()
        harness.script.slideTwoFingersDown()
        await harness.play()
        await harness.release()
        harness.script.liftAll()
        await harness.play()

        XCTAssertEqual(decision, .pass)
        XCTAssertEqual(harness.actions.calls, [.activateWindowUnderCursor, .postKeys(command("q")), .postLeftButtonRelease])
        XCTAssertEqual(harness.runtime.status.lastRecognizedGesture, .trackpad(.oneFixPressTwoSlideDown))
    }

    func testQuitIsNotSentToTheFrontmostAppWhenNoWindowUnderTheCursorActivates() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.actions.activatesWindow = false
        harness.script.placeTwoSlideFingers()
        await harness.play()
        await harness.click()
        harness.script.slideTwoFingersDown()
        await harness.play()
        await harness.release()
        harness.script.liftAll()
        await harness.play()

        XCTAssertEqual(harness.actions.calls, [.activateWindowUnderCursor])
        XCTAssertEqual(harness.runtime.status.lastRecognizedGesture, .trackpad(.oneFixPressTwoSlideDown))
    }

    func testTwoFixIndexDoubleTapRefreshes() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.twoFixIndexDoubleTap()
        await harness.play()

        XCTAssertEqual(harness.actions.calls, [.activateWindowUnderCursor, .postKeys(command("r"))])
        XCTAssertEqual(harness.runtime.status.lastRecognizedGesture, .trackpad(.twoFixIndexDoubleTap))
    }

    func testThreeFingerTapPostsMiddleClick() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.threeFingerTap()
        await harness.play()

        XCTAssertEqual(harness.actions.calls, [.postClick(.middle)])
        XCTAssertEqual(harness.runtime.status.lastRecognizedGesture, .trackpad(.threeFingerTap))
    }

    func testPinkyToIndexZoomsWindowUnderCursor() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.landOneByOne(TouchFrameScript.fingersFromIndexToPinky.reversed())
        harness.script.liftAll()
        await harness.play()

        XCTAssertEqual(harness.actions.calls, [.activateWindowUnderCursor, .zoom(.underCursor)])
        XCTAssertEqual(harness.runtime.status.lastRecognizedGesture, .trackpad(.pinkyToIndex))
    }

    func testIndexToPinkyMinimizesWindowUnderCursor() async throws {
        let harness = try IntegrationHarness(settings: .jitouchDefaults)
        harness.script.landOneByOne(TouchFrameScript.fingersFromIndexToPinky)
        harness.script.liftAll()
        await harness.play()

        XCTAssertEqual(harness.actions.calls, [.activateWindowUnderCursor, .minimize(.underCursor)])
        XCTAssertEqual(harness.runtime.status.lastRecognizedGesture, .trackpad(.indexToPinky))
    }

    private func command(_ character: Character) -> KeyCombination {
        KeyCombination(key: .character(character), modifiers: .command)
    }
}
