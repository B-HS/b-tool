import XCTest
import GestureCore
import GestureEngine

final class MultiFingerTapAndClickTests: XCTestCase {
    private static let threeFingers = [1: point(0.4, 0.5), 2: point(0.5, 0.52), 3: point(0.6, 0.5)]
    private static let fourFingers = [1: point(0.3, 0.5), 2: point(0.4, 0.52), 3: point(0.5, 0.53), 4: point(0.6, 0.5)]

    func testThreeFingerTap() {
        XCTAssertEqual(tap(Self.threeFingers), [.threeFingerTap])
    }

    func testThreeFingerTapFiresWhenFingersLiftOneByOne() {
        var harness = GestureHarness()
        harness.script.touchDown(Self.threeFingers)
        harness.script.hold(for: 0.05)
        harness.script.lift(1)
        harness.script.lift(2)
        harness.script.lift(3)
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.threeFingerTap))])
    }

    func testSlowThreeFingerTapIsIgnored() {
        XCTAssertEqual(tap(Self.threeFingers, holding: 0.3), [])
        let shortTaps = makeConfiguration(parameters: RecognitionParameters(tapDuration: 0.15))
        XCTAssertEqual(tap(Self.threeFingers, holding: 0.2, configuration: shortTaps), [])
        XCTAssertEqual(tap(Self.threeFingers, holding: 0.2), [.threeFingerTap])
    }

    func testMovingThreeFingerTapIsIgnored() {
        var harness = GestureHarness()
        harness.script.touchDown(Self.threeFingers)
        harness.script.move(2, to: point(0.5, 0.56), over: 0.05)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testFourthFingerTurnsThreeFingerTapIntoFourFingerTap() {
        var harness = GestureHarness()
        harness.script.touchDown([1: point(0.3, 0.5), 2: point(0.4, 0.52), 3: point(0.5, 0.53)])
        harness.script.touchDown(4, at: point(0.6, 0.5))
        harness.script.hold(for: 0.05)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.fourFingerTap))])
        XCTAssertNil(harness.recognizer.nextDeadline)
    }

    func testFourFingerTapAndFiveFingers() {
        XCTAssertEqual(tap(Self.fourFingers), [.fourFingerTap])
        XCTAssertEqual(tap(Self.fourFingers.merging([5: point(0.7, 0.45)]) { first, _ in first }), [])
    }

    func testFourFingerTapLandedOneByOneWaitsHalfTapDuration() throws {
        var harness = GestureHarness(configuration: makeConfiguration(parameters: RecognitionParameters(tapDuration: 0.4)))
        for (id, position) in Self.fourFingers.sorted(by: { $0.key < $1.key }) {
            harness.script.touchDown(id, at: position)
        }
        harness.script.hold(for: 0.05)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
        let deadline = try XCTUnwrap(harness.recognizer.nextDeadline)
        XCTAssertEqual(deadline - harness.lastFrameTime, 0.2, accuracy: 1e-9)
        XCTAssertEqual(harness.recognizer.advance(to: deadline), [.discrete(.trackpad(.fourFingerTap))])
    }

    func testUnavailableTapIsNotEmitted() {
        XCTAssertEqual(tap(Self.threeFingers, configuration: makeConfiguration(excluding: [.threeFingerTap])), [])
    }

    func testClickWithThreeOrFourFingersReportsClickGestureAndSuppressesTap() {
        var harness = GestureHarness()
        harness.script.touchDown(Self.threeFingers)
        harness.script.hold(for: 0.03)
        _ = harness.play()
        XCTAssertEqual(harness.click(), ClickAssessment(disposition: .pass, clickGesture: .threeFingerClick, events: []))
        XCTAssertEqual(harness.release(), [])
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])

        harness.script.touchDown(Self.fourFingers)
        harness.script.hold(for: 0.03)
        _ = harness.play()
        XCTAssertEqual(harness.click().clickGesture, .fourFingerClick)
        XCTAssertEqual(harness.release(), [])
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testClickGestureIsReportedRegardlessOfBindings() {
        var harness = GestureHarness(configuration: makeConfiguration(excluding: [.threeFingerClick]))
        harness.script.touchDown(Self.threeFingers)
        _ = harness.play()
        XCTAssertEqual(harness.click().clickGesture, .threeFingerClick)
    }

    func testClickWithTwoFingersReportsNoClickGesture() {
        var harness = GestureHarness()
        harness.script.touchDown([1: point(0.4, 0.5), 2: point(0.5, 0.5)])
        _ = harness.play()
        XCTAssertEqual(harness.click(.right), .pass)
    }

    func testDisabledRecognizerEmitsNothingAndReportsNoClickGesture() {
        let disabled = makeConfiguration(isEnabled: false)
        XCTAssertEqual(tap(Self.threeFingers, configuration: disabled), [])
        var harness = GestureHarness(configuration: disabled)
        harness.script.touchDown(Self.threeFingers)
        _ = harness.play()
        XCTAssertEqual(harness.click(), .pass)
    }

    func testTwoFixDoubleTapTakesPriorityOverThreeFingerTapInSameTouch() {
        XCTAssertEqual(quickDoubleTapThenLift(), [.twoFixIndexDoubleTap])
        XCTAssertEqual(
            quickDoubleTapThenLift(configuration: makeConfiguration(excluding: [.twoFixIndexDoubleTap])),
            [.threeFingerTap]
        )
    }

    private func tap(
        _ fingers: [Int: TouchPoint],
        holding duration: TimeInterval = 0.08,
        configuration: GestureRecognizerConfiguration = makeConfiguration()
    ) -> [TrackpadGesture] {
        var harness = GestureHarness(configuration: configuration)
        harness.script.touchDown(fingers)
        harness.script.hold(for: duration)
        harness.script.liftAll()
        let events = harness.play()
        XCTAssertEqual(events.count, events.trackpadGestures.count)
        return events.trackpadGestures
    }

    private func quickDoubleTapThenLift(configuration: GestureRecognizerConfiguration = makeConfiguration()) -> [TrackpadGesture] {
        var harness = GestureHarness(configuration: configuration)
        harness.script.touchDown([2: point(0.5, 0.5), 3: point(0.6, 0.5)])
        harness.script.hold(for: 0.016)
        harness.script.touchDown(1, at: point(0.38, 0.5))
        harness.script.hold(for: 0.03)
        harness.script.lift(1)
        harness.script.hold(for: 0.03)
        harness.script.touchDown(1, at: point(0.38, 0.5))
        harness.script.hold(for: 0.03)
        harness.script.lift(1)
        harness.script.hold(for: 0.016)
        harness.script.liftAll()
        return harness.play().trackpadGestures
    }
}
