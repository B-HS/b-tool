import XCTest
import GestureCore
import GestureEngine

final class SwipeAndPinchTests: XCTestCase {
    private static let threeFingers = [1: point(0.4, 0.5), 2: point(0.5, 0.55), 3: point(0.6, 0.5)]
    private static let fourFingers = [1: point(0.3, 0.5), 2: point(0.4, 0.55), 3: point(0.5, 0.56), 4: point(0.6, 0.5)]
    private static let pinchFingers = [1: point(0.4, 0.4), 2: point(0.5, 0.55), 3: point(0.6, 0.5)]

    func testThreeFingerSwipeInFourDirections() {
        XCTAssertEqual(swipe(Self.threeFingers, dx: 0, dy: 0.15), [.threeSwipeUp])
        XCTAssertEqual(swipe(Self.threeFingers, dx: 0, dy: -0.15), [.threeSwipeDown])
        XCTAssertEqual(swipe(Self.threeFingers, dx: -0.12, dy: 0), [.threeSwipeLeft])
        XCTAssertEqual(swipe(Self.threeFingers, dx: 0.12, dy: 0), [.threeSwipeRight])
    }

    func testFourFingerSwipeInFourDirections() {
        XCTAssertEqual(swipe(Self.fourFingers, dx: 0, dy: 0.15), [.fourSwipeUp])
        XCTAssertEqual(swipe(Self.fourFingers, dx: 0, dy: -0.15), [.fourSwipeDown])
        XCTAssertEqual(swipe(Self.fourFingers, dx: -0.12, dy: 0), [.fourSwipeLeft])
        XCTAssertEqual(swipe(Self.fourFingers, dx: 0.12, dy: 0), [.fourSwipeRight])
    }

    func testShortSwipesAreIgnored() {
        XCTAssertEqual(swipe(Self.threeFingers, dx: 0, dy: 0.11), [])
        XCTAssertEqual(swipe(Self.threeFingers, dx: 0.09, dy: 0), [])
        XCTAssertEqual(swipe(Self.fourFingers, dx: 0, dy: 0.11), [])
        XCTAssertEqual(swipe(Self.fourFingers, dx: 0.09, dy: 0), [])
    }

    func testSwipeNeedsEveryFingerToMove() {
        var harness = GestureHarness()
        harness.script.touchDown(Self.threeFingers)
        harness.script.move([1: point(0.4, 0.75), 2: point(0.5, 0.8)], over: 0.15)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testSameSwipeDirectionDoesNotRepeatButOppositeDoes() {
        var harness = GestureHarness()
        harness.script.touchDown(Self.threeFingers)
        harness.script.move(Self.moved(Self.threeFingers, dx: 0, dy: 0.15), over: 0.1)
        harness.script.move(Self.moved(Self.threeFingers, dx: 0, dy: 0.3), over: 0.1)
        harness.script.move(Self.moved(Self.threeFingers, dx: 0, dy: 0), over: 0.15)
        harness.script.liftAll()
        XCTAssertEqual(harness.play().trackpadGestures, [.threeSwipeUp, .threeSwipeDown])
    }

    func testLeftHandedModeKeepsPhysicalSwipeDirection() {
        let leftHanded = makeConfiguration(parameters: RecognitionParameters(handedness: .left))
        XCTAssertEqual(swipe(Self.threeFingers, dx: -0.12, dy: 0, configuration: leftHanded), [.threeSwipeLeft])
        XCTAssertEqual(swipe(Self.fourFingers, dx: 0.12, dy: 0, configuration: leftHanded), [.fourSwipeRight])
    }

    func testUnavailableSwipeIsNotEmitted() {
        let withoutSwipeUp = makeConfiguration(excluding: [.threeSwipeUp, .fourSwipeUp])
        XCTAssertEqual(swipe(Self.threeFingers, dx: 0, dy: 0.15, configuration: withoutSwipeUp), [])
        XCTAssertEqual(swipe(Self.fourFingers, dx: 0, dy: 0.15, configuration: withoutSwipeUp), [])
    }

    func testThreeFingerPinchOutAndIn() {
        let spread = [1: point(0.3, 0.32), 3: point(0.72, 0.58)]
        XCTAssertEqual(pinch(from: Self.pinchFingers, to: spread), [.threeFingerPinchOut])
        XCTAssertEqual(
            pinch(from: Self.pinchFingers.merging(spread) { _, spread in spread }, to: [1: point(0.4, 0.4), 3: point(0.6, 0.5)]),
            [.threeFingerPinchIn]
        )
    }

    func testPinchRepeatsOnlyAfterOppositePinch() {
        var harness = GestureHarness()
        harness.script.touchDown(Self.pinchFingers)
        harness.script.move([1: point(0.3, 0.32), 3: point(0.72, 0.58)], over: 0.1)
        harness.script.move([1: point(0.2, 0.24), 3: point(0.84, 0.66)], over: 0.1)
        harness.script.move([1: point(0.42, 0.42), 3: point(0.6, 0.5)], over: 0.1)
        harness.script.liftAll()
        XCTAssertEqual(harness.play().trackpadGestures, [.threeFingerPinchOut, .threeFingerPinchIn])
    }

    func testSmallOrOneSidedPinchIsIgnored() {
        XCTAssertEqual(pinch(from: Self.pinchFingers, to: [1: point(0.35, 0.36), 3: point(0.66, 0.54)]), [])
        XCTAssertEqual(pinch(from: Self.pinchFingers, to: [3: point(0.85, 0.65)]), [])
    }

    func testIndexRingDistanceScalesPinchThreshold() {
        let wideHand = makeConfiguration(parameters: RecognitionParameters(indexRingDistance: 0.45))
        let spread = [1: point(0.3, 0.32), 3: point(0.72, 0.58)]
        XCTAssertEqual(pinch(from: Self.pinchFingers, to: spread, configuration: wideHand), [])
        XCTAssertEqual(pinch(from: Self.pinchFingers, to: spread), [.threeFingerPinchOut])
    }

    func testThreeFingerSwipeInTheSameFrameSkipsPinch() {
        let fanningUp = [1: point(0.2, 0.52), 2: point(0.5, 0.67), 3: point(0.8, 0.62)]
        XCTAssertEqual(pinch(from: Self.pinchFingers, to: fanningUp, over: TouchFrameScript.defaultFrameInterval), [.threeSwipeUp])
        XCTAssertEqual(
            pinch(
                from: Self.pinchFingers,
                to: fanningUp,
                over: TouchFrameScript.defaultFrameInterval,
                configuration: makeConfiguration(excluding: [.threeSwipeUp])
            ),
            [.threeFingerPinchOut]
        )
    }

    private func swipe(
        _ fingers: [Int: TouchPoint],
        dx: Double,
        dy: Double,
        configuration: GestureRecognizerConfiguration = makeConfiguration()
    ) -> [TrackpadGesture] {
        var harness = GestureHarness(configuration: configuration)
        harness.script.touchDown(fingers)
        harness.script.move(Self.moved(fingers, dx: dx, dy: dy), over: 0.15)
        harness.script.liftAll()
        let events = harness.play()
        XCTAssertEqual(events.count, events.trackpadGestures.count)
        return events.trackpadGestures
    }

    private func pinch(
        from fingers: [Int: TouchPoint],
        to targets: [Int: TouchPoint],
        over duration: TimeInterval = 0.12,
        configuration: GestureRecognizerConfiguration = makeConfiguration()
    ) -> [TrackpadGesture] {
        var harness = GestureHarness(configuration: configuration)
        harness.script.touchDown(fingers)
        harness.script.hold(for: 0.016)
        harness.script.move(targets, over: duration)
        harness.script.liftAll()
        let events = harness.play()
        XCTAssertEqual(events.count, events.trackpadGestures.count)
        return events.trackpadGestures
    }

    private static func moved(_ fingers: [Int: TouchPoint], dx: Double, dy: Double) -> [Int: TouchPoint] {
        fingers.mapValues { point($0.x + dx, $0.y + dy) }
    }
}
