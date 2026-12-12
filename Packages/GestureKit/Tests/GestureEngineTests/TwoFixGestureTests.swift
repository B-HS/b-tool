import XCTest
import GestureCore
import GestureEngine

final class TwoFixGestureTests: XCTestCase {
    func testDoubleTapNamesTheTappingFingerPosition() {
        XCTAssertEqual(doubleTap(resting: [point(0.5, 0.5), point(0.6, 0.5)], tappingAt: point(0.38, 0.5)), [.twoFixIndexDoubleTap])
        XCTAssertEqual(doubleTap(resting: [point(0.35, 0.5), point(0.6, 0.5)], tappingAt: point(0.48, 0.5)), [.twoFixMiddleDoubleTap])
        XCTAssertEqual(doubleTap(resting: [point(0.35, 0.5), point(0.48, 0.5)], tappingAt: point(0.6, 0.5)), [.twoFixRingDoubleTap])
    }

    func testDoubleTapWithLongPauseBetweenTapsIsIgnored() {
        XCTAssertEqual(doubleTap(tappingAt: point(0.38, 0.5), pause: 0.3), [])
        XCTAssertEqual(doubleTap(tappingAt: point(0.38, 0.5), pause: 0.2), [.twoFixIndexDoubleTap])
    }

    func testDoubleTapWithSlowTapIsIgnored() {
        XCTAssertEqual(doubleTap(tappingAt: point(0.38, 0.5), holding: 0.3), [])
    }

    func testDoubleTapLandingElsewhereIsIgnored() {
        XCTAssertEqual(doubleTap(tappingAt: point(0.38, 0.5), secondTapAt: point(0.38, 0.56)), [])
        XCTAssertEqual(doubleTap(tappingAt: point(0.38, 0.5), secondTapAt: point(0.38, 0.52)), [.twoFixIndexDoubleTap])
    }

    func testDoubleTapWithLightContactIsIgnored() {
        XCTAssertEqual(doubleTap(tappingAt: point(0.38, 0.5), size: 0.1), [])
        XCTAssertEqual(doubleTap(tappingAt: point(0.38, 0.5), size: 0.2), [.twoFixIndexDoubleTap])
    }

    func testSingleTapOnTwoRestingFingersIsIgnored() {
        var harness = GestureHarness()
        placeRestingFingers(&harness.script, at: [point(0.5, 0.5), point(0.6, 0.5)])
        harness.script.touchDown(1, at: point(0.38, 0.5))
        harness.script.hold(for: 0.05)
        harness.script.lift(1)
        harness.script.hold(for: 0.3)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testLeftHandedModeNamesPhysicallyRightmostFingerIndex() {
        let leftHanded = makeConfiguration(parameters: RecognitionParameters(handedness: .left))
        let resting = [point(0.35, 0.5), point(0.48, 0.5)]
        XCTAssertEqual(doubleTap(resting: resting, tappingAt: point(0.6, 0.5), configuration: leftHanded), [.twoFixIndexDoubleTap])
    }

    func testOneSlideInFourDirections() {
        XCTAssertEqual(oneSlide(to: point(0.38, 0.62)), [.twoFixOneSlideUp])
        XCTAssertEqual(oneSlide(to: point(0.38, 0.38)), [.twoFixOneSlideDown])
        XCTAssertEqual(oneSlide(to: point(0.28, 0.5)), [.twoFixOneSlideLeft])
        XCTAssertEqual(oneSlide(to: point(0.46, 0.5)), [.twoFixOneSlideRight])
    }

    func testOneSlideRepeatsAfterEachPause() {
        var harness = GestureHarness()
        placeRestingFingers(&harness.script, at: [point(0.5, 0.5), point(0.6, 0.5)])
        harness.script.touchDown(1, at: point(0.38, 0.5))
        harness.script.hold(for: 0.03)
        harness.script.move(1, to: point(0.38, 0.6), over: 0.1)
        harness.script.hold(for: 0.03)
        harness.script.move(1, to: point(0.38, 0.7), over: 0.1)
        harness.script.hold(for: 0.03)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.twoFixOneSlideUp)), .discrete(.trackpad(.twoFixOneSlideUp))])
    }

    func testOneSlideFiresWhenSlidingFingerLifts() {
        var harness = GestureHarness()
        placeRestingFingers(&harness.script, at: [point(0.5, 0.5), point(0.6, 0.5)])
        harness.script.touchDown(1, at: point(0.38, 0.5))
        harness.script.move(1, to: point(0.38, 0.38), over: 0.1)
        harness.script.lift(1)
        harness.script.hold(for: 0.016)
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.twoFixOneSlideDown))])
    }

    func testShortOneSlideIsIgnored() {
        XCTAssertEqual(oneSlide(to: point(0.38, 0.56)), [])
        XCTAssertEqual(oneSlide(to: point(0.33, 0.5)), [])
    }

    func testOneSlideWithMovingRestingFingerIsIgnored() {
        var harness = GestureHarness()
        placeRestingFingers(&harness.script, at: [point(0.5, 0.5), point(0.6, 0.5)])
        harness.script.touchDown(1, at: point(0.38, 0.5))
        harness.script.move([1: point(0.38, 0.62), 2: point(0.5, 0.55)], over: 0.1)
        harness.script.hold(for: 0.03)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testOneSlideNeedsCloseRestingFingers() {
        XCTAssertEqual(oneSlide(to: point(0.38, 0.62), resting: [point(0.5, 0.5), point(0.85, 0.5)]), [])
    }

    func testIndexRingDistanceScalesOneSlideTravel() {
        let wideHand = makeConfiguration(parameters: RecognitionParameters(indexRingDistance: 0.45))
        XCTAssertEqual(oneSlide(to: point(0.38, 0.6), configuration: wideHand), [])
        XCTAssertEqual(oneSlide(to: point(0.38, 0.6)), [.twoFixOneSlideUp])
    }

    func testLeftHandedModeKeepsPhysicalSlideDirection() {
        let leftHanded = makeConfiguration(parameters: RecognitionParameters(handedness: .left))
        let resting = [point(0.5, 0.5), point(0.4, 0.5)]
        XCTAssertEqual(oneSlide(from: point(0.62, 0.5), to: point(0.52, 0.5), resting: resting, configuration: leftHanded), [.twoFixOneSlideLeft])
        XCTAssertEqual(oneSlide(from: point(0.62, 0.5), to: point(0.52, 0.5), resting: resting), [])
    }

    private func placeRestingFingers(_ script: inout TouchFrameScript, at positions: [TouchPoint]) {
        script.touchDown([2: positions[0], 3: positions[1]])
        script.hold(for: 0.3)
    }

    private func doubleTap(
        resting: [TouchPoint] = [point(0.5, 0.5), point(0.6, 0.5)],
        tappingAt tapping: TouchPoint,
        secondTapAt secondTapping: TouchPoint? = nil,
        holding holdDuration: TimeInterval = 0.05,
        pause: TimeInterval = 0.05,
        size: Double = TouchFrameScript.defaultContactSize,
        configuration: GestureRecognizerConfiguration = makeConfiguration()
    ) -> [TrackpadGesture] {
        var harness = GestureHarness(configuration: configuration)
        placeRestingFingers(&harness.script, at: resting)
        harness.script.touchDown(1, at: tapping, size: size)
        harness.script.hold(for: holdDuration)
        harness.script.lift(1)
        harness.script.hold(for: pause)
        harness.script.touchDown(1, at: secondTapping ?? tapping, size: size)
        harness.script.hold(for: holdDuration)
        harness.script.lift(1)
        harness.script.hold(for: 0.016)
        harness.script.liftAll()
        let events = harness.play()
        XCTAssertEqual(events.count, events.trackpadGestures.count)
        return events.trackpadGestures
    }

    private func oneSlide(
        from start: TouchPoint = point(0.38, 0.5),
        to target: TouchPoint,
        resting: [TouchPoint] = [point(0.5, 0.5), point(0.6, 0.5)],
        configuration: GestureRecognizerConfiguration = makeConfiguration()
    ) -> [TrackpadGesture] {
        var harness = GestureHarness(configuration: configuration)
        placeRestingFingers(&harness.script, at: resting)
        harness.script.touchDown(1, at: start)
        harness.script.hold(for: 0.03)
        harness.script.move(1, to: target, over: 0.1)
        harness.script.hold(for: 0.03)
        harness.script.liftAll()
        let events = harness.play()
        XCTAssertEqual(events.count, events.trackpadGestures.count)
        return events.trackpadGestures
    }
}
