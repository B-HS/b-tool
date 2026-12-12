import XCTest
import GestureCore
import GestureEngine

final class SequentialTouchTests: XCTestCase {
    private static let indexToPinkyOrder: [(id: Int, position: TouchPoint)] = [
        (1, point(0.3, 0.5)),
        (2, point(0.4, 0.55)),
        (3, point(0.5, 0.56)),
        (4, point(0.6, 0.5)),
    ]
    private static let landingGap: TimeInterval = 0.05

    func testIndexToPinkyAndPinkyToIndex() {
        XCTAssertEqual(sequentialTap(Self.indexToPinkyOrder), [.indexToPinky])
        XCTAssertEqual(sequentialTap(Self.indexToPinkyOrder.reversed()), [.pinkyToIndex])
    }

    func testLeftHandedModeNamesFingersFromTheLeftHand() {
        let leftHanded = makeConfiguration(parameters: RecognitionParameters(handedness: .left))
        XCTAssertEqual(sequentialTap(Self.indexToPinkyOrder.reversed(), configuration: leftHanded), [.indexToPinky])
    }

    func testSlowLandingIsIgnored() {
        XCTAssertEqual(sequentialTap(Self.indexToPinkyOrder, gap: 0.3), [])
    }

    func testLingeringAfterLastLandingIsIgnored() {
        XCTAssertEqual(sequentialTap(Self.indexToPinkyOrder, holding: 0.3), [])
    }

    func testLandingsOneFrameApartAreAFourFingerTapNotASequence() throws {
        var harness = GestureHarness()
        play(Self.indexToPinkyOrder, gap: harness.script.frameInterval, holding: 0.05, into: &harness.script)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
        let deadline = try XCTUnwrap(harness.recognizer.nextDeadline)
        XCTAssertEqual(harness.recognizer.advance(to: deadline), [.discrete(.trackpad(.fourFingerTap))])
    }

    func testInconsistentOrderIsAnImmediateFourFingerTap() {
        let order = [1, 0, 2, 3].map { Self.indexToPinkyOrder[$0] }
        var harness = GestureHarness()
        play(order, gap: Self.landingGap, holding: 0.05, into: &harness.script)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.fourFingerTap))])
        XCTAssertNil(harness.recognizer.nextDeadline)
    }

    func testTwoFingersLandingTogetherBreakTheSequence() {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.3, 0.5))
        harness.script.hold(for: Self.landingGap - harness.script.frameInterval)
        harness.script.touchDown([2: point(0.4, 0.55), 3: point(0.5, 0.56)])
        harness.script.hold(for: Self.landingGap - harness.script.frameInterval)
        harness.script.touchDown(4, at: point(0.6, 0.5))
        harness.script.hold(for: 0.03)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.fourFingerTap))])
    }

    func testMovingAfterTheLastLandingCancelsTheSequence() {
        var harness = GestureHarness()
        play(Self.indexToPinkyOrder, gap: Self.landingGap, holding: 0, into: &harness.script)
        harness.script.move(Dictionary(uniqueKeysWithValues: Self.indexToPinkyOrder.map { ($0.id, point($0.position.x, $0.position.y + 0.11)) }), over: 0.05)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testLiftingDuringTheSequenceCancelsIt() {
        var harness = GestureHarness()
        play(Array(Self.indexToPinkyOrder.prefix(3)), gap: Self.landingGap, holding: 0, into: &harness.script)
        harness.script.lift(2)
        harness.script.hold(for: 0.008)
        harness.script.touchDown(4, at: point(0.6, 0.5))
        harness.script.hold(for: 0.03)
        harness.script.liftAll()
        XCTAssertFalse(harness.play().trackpadGestures.contains(.indexToPinky))
    }

    func testSequenceCompletingAfterStaggeredLiftCancelsDeferredFourFingerTap() throws {
        var harness = GestureHarness()
        play(Self.indexToPinkyOrder, gap: 0.03, holding: 0.03, into: &harness.script)
        harness.script.lift([1, 2, 3])
        harness.script.hold(for: 0.008)
        XCTAssertEqual(harness.play(), [])
        let deadline = try XCTUnwrap(harness.recognizer.nextDeadline)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.indexToPinky))])
        XCTAssertNil(harness.recognizer.nextDeadline)
        XCTAssertEqual(harness.recognizer.advance(to: deadline), [])
    }

    func testDeferredFourFingerTapWinsWhenTheSequenceDoesNotComplete() throws {
        var harness = GestureHarness()
        play(Self.indexToPinkyOrder, gap: 0.03, holding: 0.03, into: &harness.script)
        harness.script.lift([1, 2, 3])
        harness.script.hold(for: 0.008)
        XCTAssertEqual(harness.play(), [])
        let deadline = try XCTUnwrap(harness.recognizer.nextDeadline)
        XCTAssertEqual(harness.recognizer.advance(to: deadline), [.discrete(.trackpad(.fourFingerTap))])
        harness.script.wait(deadline - harness.script.currentTime)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testUnavailableSequenceLetsFourFingerTapThroughAtOnce() {
        var harness = GestureHarness(configuration: makeConfiguration(excluding: [.indexToPinky]))
        play(Self.indexToPinkyOrder, gap: Self.landingGap, holding: 0.05, into: &harness.script)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.fourFingerTap))])
        XCTAssertNil(harness.recognizer.nextDeadline)

        var reversed = GestureHarness(configuration: makeConfiguration(excluding: [.indexToPinky]))
        play(Self.indexToPinkyOrder.reversed(), gap: Self.landingGap, holding: 0.05, into: &reversed.script)
        reversed.script.liftAll()
        XCTAssertEqual(reversed.play(), [.discrete(.trackpad(.pinkyToIndex))])
    }

    private func sequentialTap(
        _ order: [(id: Int, position: TouchPoint)],
        gap: TimeInterval = landingGap,
        holding duration: TimeInterval = 0.05,
        configuration: GestureRecognizerConfiguration = makeConfiguration()
    ) -> [TrackpadGesture] {
        var harness = GestureHarness(configuration: configuration)
        play(order, gap: gap, holding: duration, into: &harness.script)
        harness.script.liftAll()
        let events = harness.play()
        XCTAssertEqual(events.count, events.trackpadGestures.count)
        XCTAssertNil(harness.recognizer.nextDeadline)
        return events.trackpadGestures
    }

    private func play(
        _ order: [(id: Int, position: TouchPoint)],
        gap: TimeInterval,
        holding duration: TimeInterval,
        into script: inout TouchFrameScript
    ) {
        for (index, finger) in order.enumerated() {
            if index > 0 {
                script.hold(for: gap - script.frameInterval)
            }
            script.touchDown(finger.id, at: finger.position)
        }
        script.hold(for: duration)
    }
}
