import XCTest
import GestureCore
import GestureEngine

final class OneFixGestureTests: XCTestCase {
    func testTapRightOfRestingFingerIsRightTap() {
        XCTAssertEqual(oneFixTap(tappingAt: point(0.55, 0.5)), [.oneFixRightTap])
    }

    func testTapLeftOfRestingFingerIsLeftTap() {
        XCTAssertEqual(oneFixTap(tappingAt: point(0.25, 0.5)), [.oneFixLeftTap])
    }

    func testTapLongerThanTapDurationIsIgnored() {
        XCTAssertEqual(oneFixTap(tappingAt: point(0.55, 0.5), holding: 0.3), [])
    }

    func testTapFartherThanMaximumSpreadIsIgnored() {
        XCTAssertEqual(oneFixTap(tappingAt: point(0.8, 0.5)), [])
        XCTAssertEqual(oneFixTap(tappingAt: point(0.75, 0.5)), [.oneFixRightTap])
    }

    func testTapRightAfterFirstFingerLandsIsIgnored() {
        XCTAssertEqual(oneFixTap(tappingAt: point(0.55, 0.5), restingFor: 0.04), [])
        XCTAssertEqual(oneFixTap(tappingAt: point(0.55, 0.5), restingFor: 0.064), [.oneFixRightTap])
    }

    func testTapThatMovesIsIgnored() {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.4, 0.5))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(0.55, 0.5))
        harness.script.move(2, to: point(0.55, 0.54), over: 0.03)
        harness.script.lift(2)
        harness.script.hold(for: 0.016)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testThirdFingerCancelsTap() {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.4, 0.5))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(0.55, 0.5))
        harness.script.touchDown(3, at: point(0.65, 0.5))
        harness.script.lift([2, 3])
        harness.script.hold(for: 0.016)
        harness.script.liftAll()
        XCTAssertFalse(harness.play().trackpadGestures.contains(.oneFixRightTap))
    }

    func testTapDurationSettingIsApplied() {
        let shortTaps = makeConfiguration(parameters: RecognitionParameters(tapDuration: 0.15))
        XCTAssertEqual(oneFixTap(tappingAt: point(0.55, 0.5), holding: 0.2, configuration: shortTaps), [])
        XCTAssertEqual(oneFixTap(tappingAt: point(0.55, 0.5), holding: 0.2), [.oneFixRightTap])
    }

    func testSensitivitySettingIsApplied() {
        let firmTaps = makeConfiguration(parameters: RecognitionParameters(sensitivity: 6))
        XCTAssertEqual(oneFixTap(tappingAt: point(0.55, 0.5), size: 0.5), [.oneFixRightTap])
        XCTAssertEqual(oneFixTap(tappingAt: point(0.55, 0.5), size: 0.5, configuration: firmTaps), [])
        XCTAssertEqual(oneFixTap(tappingAt: point(0.55, 0.5), size: 0.4), [])
    }

    func testCharacterRecognitionLimitsTapSpreadToIndexRingDistance() {
        let drawing = makeConfiguration(
            parameters: RecognitionParameters(indexRingDistance: 0.1),
            characterRecognition: CharacterRecognitionSettings(isEnabled: true)
        )
        XCTAssertEqual(oneFixTap(tappingAt: point(0.55, 0.5), configuration: drawing), [])
        XCTAssertEqual(oneFixTap(tappingAt: point(0.48, 0.55), configuration: drawing), [.oneFixRightTap])
    }

    func testLeftHandedModeKeepsPhysicalSideForDiagonalTap() {
        let leftHanded = makeConfiguration(parameters: RecognitionParameters(handedness: .left))
        let upperLeft = point(0.45, 0.6)
        XCTAssertEqual(oneFixTap(tappingAt: upperLeft, fixedAt: point(0.5, 0.5)), [.oneFixRightTap])
        XCTAssertEqual(oneFixTap(tappingAt: upperLeft, fixedAt: point(0.5, 0.5), configuration: leftHanded), [.oneFixLeftTap])
        XCTAssertEqual(oneFixTap(tappingAt: point(0.35, 0.5), fixedAt: point(0.5, 0.5), configuration: leftHanded), [.oneFixLeftTap])
    }

    func testUnavailableTapIsNotEmitted() {
        let withoutRightTap = makeConfiguration(excluding: [.oneFixRightTap])
        XCTAssertEqual(oneFixTap(tappingAt: point(0.55, 0.5), configuration: withoutRightTap), [])
    }

    func testClickIsSuppressedOnlyWhileTapIsPendingOrJustRecognized() {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.4, 0.5))
        harness.script.hold(for: 0.1)
        XCTAssertEqual(harness.play(), [])
        XCTAssertEqual(harness.click(), .pass)
        _ = harness.release()

        harness.script.touchDown(2, at: point(0.55, 0.5))
        harness.script.hold(for: 0.03)
        XCTAssertEqual(harness.play(), [])
        XCTAssertEqual(harness.click().disposition, .suppress)
        _ = harness.release()

        harness.script.lift(2)
        harness.script.hold(for: 0.008)
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.oneFixRightTap))])
        XCTAssertEqual(harness.click(after: 0.04).disposition, .suppress)
        _ = harness.release()
        XCTAssertEqual(harness.click(after: 0.1).disposition, .pass)
    }

    func testOnlyLeftButtonIsClaimedWhileTapIsPending() {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.4, 0.5))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(0.55, 0.5))
        harness.script.hold(for: 0.03)
        XCTAssertEqual(harness.play(), [])

        XCTAssertEqual(harness.click(.right), .pass)
        _ = harness.release(.right)
        XCTAssertEqual(harness.click(.other), .pass)
        _ = harness.release(.other)
        XCTAssertEqual(harness.click(.left).disposition, .suppress)
    }

    func testClickPassesWhenTapsAreUnavailable() {
        var harness = GestureHarness(configuration: makeConfiguration(excluding: [.oneFixLeftTap, .oneFixRightTap]))
        harness.script.touchDown(1, at: point(0.4, 0.5))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(0.55, 0.5))
        _ = harness.play()
        XCTAssertEqual(harness.click(), .pass)
    }

    func testSpreadingSlideDoesNotEnterWindowManipulation() {
        XCTAssertEqual(oneFixSlide(slidingTo: point(0.65, 0.5)), [])
    }

    func testSlowSlideDoesNotEnterWindowManipulation() {
        XCTAssertEqual(oneFixSlide(slidingTo: point(0.5, 0.35), over: 0.9), [])
        XCTAssertEqual(oneFixSlide(slidingTo: point(0.5, 0.35), over: 0.3), [.windowManipulation(.began(.move))])
    }

    func testSlideWithMovingFixedFingerDoesNotEnterWindowManipulation() {
        XCTAssertEqual(oneFixSlide(slidingTo: point(0.5, 0.35), fixedTo: point(0.4, 0.53)), [])
    }

    func testSlideWhileButtonIsPressedDoesNotEnterWindowManipulation() {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.4, 0.5))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(0.5, 0.5))
        _ = harness.play()
        _ = harness.click()
        XCTAssertEqual(harness.liftSlidingFingerAfterSlide(to: point(0.5, 0.35)), [])
    }

    func testTwoSlideDownAndUp() {
        XCTAssertEqual(oneFixTwoSlide(by: -0.15), [.oneFixTwoSlideDown])
        XCTAssertEqual(oneFixTwoSlide(by: 0.15), [.oneFixTwoSlideUp])
    }

    func testTwoSlideShorterThanMeanTravelIsIgnored() {
        XCTAssertEqual(oneFixTwoSlide(by: -0.12), [])
    }

    func testTwoSlideFiresOncePerTouch() {
        var harness = GestureHarness()
        placeTwoSlideFingers(&harness.script)
        harness.script.move([2: point(0.45, 0.4), 3: point(0.55, 0.4)], over: 0.1)
        harness.script.move([2: point(0.45, 0.25), 3: point(0.55, 0.25)], over: 0.1)
        harness.script.liftAll()
        XCTAssertEqual(harness.play().trackpadGestures, [.oneFixTwoSlideDown])
    }

    func testTwoSlideWithWideFixedFingerGapIsIgnored() {
        XCTAssertEqual(oneFixTwoSlide(by: -0.15, fixedAt: point(0.2, 0.5), slidingFrom: [point(0.6, 0.55), point(0.7, 0.55)]), [])
    }

    func testTwoSlideWithFourFingersIsIgnored() {
        var harness = GestureHarness()
        placeTwoSlideFingers(&harness.script)
        harness.script.touchDown(4, at: point(0.65, 0.55))
        harness.script.move([2: point(0.45, 0.4), 3: point(0.55, 0.4), 4: point(0.65, 0.4)], over: 0.1)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testTwoSlideWhilePressedIsPressVariantUntilRelease() {
        var harness = GestureHarness()
        placeTwoSlideFingers(&harness.script)
        _ = harness.play()
        XCTAssertEqual(harness.click().clickGesture, .threeFingerClick)
        harness.script.move([2: point(0.45, 0.4), 3: point(0.55, 0.4)], over: 0.1)
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.oneFixPressTwoSlideDown))])
        XCTAssertEqual(harness.release(), [])
        harness.script.liftAll()
        _ = harness.play()

        placeTwoSlideFingers(&harness.script)
        harness.script.move([2: point(0.45, 0.7), 3: point(0.55, 0.7)], over: 0.1)
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.oneFixTwoSlideUp))])
    }

    func testLeftHandedModeFixesPhysicallyRightmostFinger() {
        let leftHanded = makeConfiguration(parameters: RecognitionParameters(handedness: .left))
        let fixed = point(0.7, 0.5)
        let sliding = [point(0.55, 0.55), point(0.45, 0.55)]
        XCTAssertEqual(oneFixTwoSlide(by: -0.15, fixedAt: fixed, slidingFrom: sliding, configuration: leftHanded), [.oneFixTwoSlideDown])
        XCTAssertEqual(oneFixTwoSlide(by: -0.15, fixedAt: fixed, slidingFrom: sliding), [])
    }

    private func oneFixTap(
        tappingAt tapping: TouchPoint,
        fixedAt fixed: TouchPoint = point(0.4, 0.5),
        restingFor restDuration: TimeInterval = 0.1,
        holding holdDuration: TimeInterval = 0.05,
        size: Double = TouchFrameScript.defaultContactSize,
        configuration: GestureRecognizerConfiguration = makeConfiguration()
    ) -> [TrackpadGesture] {
        var harness = GestureHarness(configuration: configuration)
        harness.script.touchDown(1, at: fixed)
        harness.script.hold(for: restDuration - harness.script.frameInterval)
        harness.script.touchDown(2, at: tapping, size: size)
        harness.script.hold(for: holdDuration)
        harness.script.lift(2)
        harness.script.hold(for: 0.016)
        harness.script.liftAll()
        let events = harness.play()
        XCTAssertEqual(events.count, events.trackpadGestures.count)
        return events.trackpadGestures
    }

    private func oneFixSlide(
        slidingTo target: TouchPoint,
        fixedTo fixedTarget: TouchPoint = point(0.4, 0.5),
        over duration: TimeInterval = 0.1
    ) -> [GestureEvent] {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.4, 0.5))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(0.5, 0.5))
        harness.script.move([1: fixedTarget, 2: target], over: duration)
        return harness.liftSlidingFinger()
    }

    private func oneFixTwoSlide(
        by verticalTravel: Double,
        fixedAt fixed: TouchPoint = point(0.3, 0.5),
        slidingFrom starts: [TouchPoint] = [point(0.45, 0.55), point(0.55, 0.55)],
        configuration: GestureRecognizerConfiguration = makeConfiguration()
    ) -> [TrackpadGesture] {
        var harness = GestureHarness(configuration: configuration)
        placeTwoSlideFingers(&harness.script, fixedAt: fixed, slidingFrom: starts)
        harness.script.move([
            2: point(starts[0].x, starts[0].y + verticalTravel),
            3: point(starts[1].x, starts[1].y + verticalTravel),
        ], over: 0.1)
        harness.script.liftAll()
        let events = harness.play()
        XCTAssertEqual(events.count, events.trackpadGestures.count)
        return events.trackpadGestures
    }

    private func placeTwoSlideFingers(
        _ script: inout TouchFrameScript,
        fixedAt fixed: TouchPoint = point(0.3, 0.5),
        slidingFrom starts: [TouchPoint] = [point(0.45, 0.55), point(0.55, 0.55)]
    ) {
        script.touchDown(1, at: fixed)
        script.hold(for: 0.1)
        script.touchDown([2: starts[0], 3: starts[1]])
        script.hold(for: 0.03)
    }
}

private extension GestureHarness {
    mutating func liftSlidingFingerAfterSlide(to target: TouchPoint) -> [GestureEvent] {
        script.move(2, to: target, over: 0.1)
        return liftSlidingFinger()
    }
}
