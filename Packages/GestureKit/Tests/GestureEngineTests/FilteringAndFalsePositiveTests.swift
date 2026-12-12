import XCTest
import GestureCore
import GestureEngine

final class FilteringAndFalsePositiveTests: XCTestCase {
    private static let palmMajorAxis = 12.0
    private static let palmMinorAxis = 4.0

    func testOneFingerPointingAndTappingEmitNothing() {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.3, 0.3))
        harness.script.move(1, to: point(0.7, 0.6), over: 0.4)
        harness.script.liftAll()
        harness.script.wait(0.1)
        harness.script.touchDown(1, at: point(0.5, 0.5))
        harness.script.hold(for: 0.05)
        XCTAssertEqual(harness.play(), [])
        XCTAssertEqual(harness.click(), .pass)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testTwoFingerScrollEmitsNothing() {
        var harness = GestureHarness()
        harness.script.touchDown([1: point(0.45, 0.6), 2: point(0.55, 0.6)])
        harness.script.move([1: point(0.45, 0.3), 2: point(0.55, 0.3)], over: 0.3)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testTwoFingerScrollWithStaggeredLandingEmitsNothing() {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.45, 0.6))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(0.55, 0.6))
        harness.script.move([1: point(0.45, 0.3), 2: point(0.55, 0.3)], over: 0.3)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testTwoFingerTapForSecondaryClickEmitsNothingAndPassesClick() {
        var harness = GestureHarness()
        harness.script.touchDown([1: point(0.45, 0.5), 2: point(0.55, 0.5)])
        harness.script.hold(for: 0.05)
        XCTAssertEqual(harness.play(), [])
        XCTAssertEqual(harness.click(.right), .pass)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
        XCTAssertEqual(harness.click(.right), .pass)
    }

    func testPalmLandingWithTwoFingersIsNotAThreeFingerTap() {
        XCTAssertEqual(tapWithLowContact(majorAxis: Self.palmMajorAxis, minorAxis: Self.palmMinorAxis), [])
        XCTAssertEqual(tapWithLowContact(majorAxis: 0, minorAxis: 0), [.threeFingerTap])
    }

    func testRestingPalmDoesNotBlockOneFixTap() {
        var harness = GestureHarness()
        harness.script.touchDown(9, at: point(0.7, 0.08), majorAxis: Self.palmMajorAxis, minorAxis: Self.palmMinorAxis)
        harness.script.hold(for: 0.05)
        harness.script.touchDown(1, at: point(0.4, 0.6))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(0.55, 0.6))
        harness.script.hold(for: 0.05)
        harness.script.lift(2)
        harness.script.hold(for: 0.016)
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.oneFixRightTap))])
    }

    func testPalmAndSideThumbAreNotCountedForClicks() {
        var harness = GestureHarness()
        harness.script.touchDown([1: point(0.4, 0.6), 2: point(0.5, 0.62), 3: point(0.6, 0.6)])
        harness.script.touchDown(9, at: point(0.5, 0.05), majorAxis: Self.palmMajorAxis, minorAxis: Self.palmMinorAxis)
        harness.script.touchDown(8, at: point(0.05, 0.4))
        _ = harness.play()
        XCTAssertEqual(harness.click().clickGesture, .threeFingerClick)
    }

    func testSideThumbFollowsHandedness() {
        let fingers = [1: point(0.4, 0.5), 2: point(0.5, 0.52), 3: point(0.6, 0.5), 8: point(0.95, 0.4)]
        var rightHanded = GestureHarness()
        rightHanded.script.touchDown(fingers)
        _ = rightHanded.play()
        XCTAssertEqual(rightHanded.click().clickGesture, .fourFingerClick)

        var leftHanded = GestureHarness(configuration: makeConfiguration(parameters: RecognitionParameters(handedness: .left)))
        leftHanded.script.touchDown(fingers)
        _ = leftHanded.play()
        XCTAssertEqual(leftHanded.click().clickGesture, .threeFingerClick)
    }

    func testFramesFromSecondDeviceAreIgnoredWhileFirstDeviceIsTouched() {
        var primary = TouchFrameScript()
        primary.touchDown(1, at: point(0.4, 0.5))
        primary.hold(for: 0.1)
        primary.touchDown(2, at: point(0.55, 0.5))
        primary.hold(for: 0.05)
        primary.lift(2)
        primary.hold(for: 0.016)
        var secondary = TouchFrameScript(startTime: 0.004, deviceID: TouchDeviceID(rawValue: 2))
        secondary.touchDown([1: point(0.2, 0.2), 2: point(0.3, 0.2), 3: point(0.4, 0.2)])
        secondary.hold(for: 0.12)
        let frames = (primary.frames + secondary.frames).sorted { $0.timestamp < $1.timestamp }
        var recognizer = TrackpadGestureRecognizer(configuration: makeConfiguration())

        XCTAssertEqual(frames.flatMap { recognizer.process($0) }, [.discrete(.trackpad(.oneFixRightTap))])
    }

    private func tapWithLowContact(majorAxis: Double, minorAxis: Double) -> [TrackpadGesture] {
        var harness = GestureHarness()
        harness.script.touchDown([1: point(0.4, 0.6), 2: point(0.5, 0.6)])
        harness.script.touchDown(9, at: point(0.45, 0.15), majorAxis: majorAxis, minorAxis: minorAxis)
        harness.script.hold(for: 0.05)
        harness.script.liftAll()
        return harness.play().trackpadGestures
    }
}
