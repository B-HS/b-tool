import XCTest
import GestureCore
import GestureEngine

final class RealUseFalsePositiveTests: XCTestCase {
    private static let lightContactSize = 0.3
    private static let palmMajorAxis = 12.0
    private static let palmMinorAxis = 4.0
    private static let swipes: Set<TrackpadGesture> = [
        .threeSwipeUp, .threeSwipeDown, .threeSwipeLeft, .threeSwipeRight,
        .fourSwipeUp, .fourSwipeDown, .fourSwipeLeft, .fourSwipeRight,
    ]
    private static let everyConfiguration = [makeConfiguration(), drawingConfiguration(oneFinger: true)]

    func testFingerBrushingWhilePointingEmitsNothing() {
        for configuration in Self.everyConfiguration {
            for brushSize in [Self.lightContactSize, TouchFrameScript.defaultContactSize] {
                var harness = GestureHarness(configuration: configuration)
                harness.script.touchDown(1, at: point(0.5, 0.5))
                harness.script.move(1, to: point(0.6, 0.45), over: 0.15)
                harness.script.touchDown(2, at: point(0.72, 0.4), size: brushSize)
                harness.script.move(1, to: point(0.64, 0.43), over: 0.05)
                harness.script.lift(2)
                harness.script.move(1, to: point(0.8, 0.3), over: 0.2)
                harness.script.liftAll()
                XCTAssertEqual(harness.play(), [], "brush size \(brushSize)")
            }
        }
    }

    func testLightBrushNextToRestingFingerEmitsNothing() {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.5, 0.5))
        harness.script.hold(for: 0.2)
        harness.script.touchDown(2, at: point(0.6, 0.5), size: Self.lightContactSize)
        harness.script.hold(for: 0.05)
        harness.script.lift(2)
        harness.script.hold(for: 0.1)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testAsymmetricTwoFingerScrollEmitsNothing() {
        for configuration in Self.everyConfiguration {
            for landsTogether in [true, false] {
                var harness = GestureHarness(configuration: configuration)
                if landsTogether {
                    harness.script.touchDown([1: point(0.45, 0.7), 2: point(0.56, 0.72)])
                } else {
                    harness.script.touchDown(1, at: point(0.45, 0.7))
                    harness.script.touchDown(2, at: point(0.56, 0.72))
                }
                harness.script.move([1: point(0.43, 0.42), 2: point(0.57, 0.6)], over: 0.3)
                harness.script.move([1: point(0.42, 0.3), 2: point(0.58, 0.55)], over: 0.15)
                harness.script.liftAll()
                XCTAssertEqual(harness.play(), [], "lands together \(landsTogether)")
            }
        }
    }

    func testTwoFingerPinchZoomEmitsNothing() {
        let pinches: [(start: [Int: TouchPoint], end: [Int: TouchPoint])] = [
            ([1: point(0.45, 0.5), 2: point(0.55, 0.5)], [1: point(0.3, 0.45), 2: point(0.7, 0.55)]),
            ([1: point(0.3, 0.45), 2: point(0.7, 0.55)], [1: point(0.45, 0.5), 2: point(0.55, 0.5)]),
            ([1: point(0.4, 0.3), 2: point(0.5, 0.5)], [1: point(0.35, 0.2), 2: point(0.62, 0.68)]),
            ([1: point(0.35, 0.5), 2: point(0.45, 0.5)], [1: point(0.35, 0.5), 2: point(0.75, 0.5)]),
        ]
        for configuration in Self.everyConfiguration {
            for (start, end) in pinches {
                for landsTogether in [true, false] {
                    var harness = GestureHarness(configuration: configuration)
                    if landsTogether {
                        harness.script.touchDown(start)
                    } else {
                        harness.script.touchDown(1, at: start[1] ?? point(0, 0))
                        harness.script.touchDown(2, at: start[2] ?? point(0, 0))
                    }
                    harness.script.move(end, over: 0.25)
                    harness.script.liftAll()
                    XCTAssertEqual(harness.play(), [], "\(start) to \(end), lands together \(landsTogether)")
                }
            }
        }
    }

    func testThreeFingerDragEmitsOnlyBoundSwipes() {
        let start = [1: point(0.3, 0.5), 2: point(0.4, 0.55), 3: point(0.5, 0.5)]
        for configuration in [makeConfiguration(excluding: Self.swipes), makeConfiguration()] {
            var harness = GestureHarness(configuration: configuration)
            for (id, position) in start.sorted(by: { $0.key < $1.key }) {
                harness.script.touchDown(id, at: position)
            }
            harness.script.move(start.mapValues { point($0.x + 0.2, $0.y + 0.02) }, over: 0.3)
            harness.script.move(start.mapValues { point($0.x + 0.25, $0.y - 0.25) }, over: 0.3)
            harness.script.hold(for: 0.2)
            harness.script.move(start.mapValues { point($0.x + 0.1, $0.y - 0.2) }, over: 0.2)
            harness.script.liftAll()
            let events = harness.play()
            XCTAssertEqual(events.count, events.trackpadGestures.count)
            XCTAssertTrue(events.trackpadGestures.allSatisfy { Self.swipes.contains($0) }, "\(events)")
            if configuration.availableGestures.contains(.trackpad(.threeSwipeRight)) {
                XCTAssertFalse(events.isEmpty)
            } else {
                XCTAssertEqual(events, [])
            }
        }
    }

    func testPointingAndTappingWithRestingPalmEmitNothing() {
        for configuration in Self.everyConfiguration {
            var harness = GestureHarness(configuration: configuration)
            harness.script.touchDown(9, at: point(0.75, 0.05), majorAxis: Self.palmMajorAxis, minorAxis: Self.palmMinorAxis)
            harness.script.hold(for: 0.1)
            harness.script.touchDown(1, at: point(0.4, 0.6))
            harness.script.move(1, to: point(0.3, 0.75), over: 0.3)
            harness.script.lift(1)
            harness.script.hold(for: 0.05)
            harness.script.touchDown(1, at: point(0.5, 0.6))
            harness.script.hold(for: 0.05)
            harness.script.lift(1)
            harness.script.hold(for: 0.05)
            harness.script.touchDown(1, at: point(0.5, 0.65))
            harness.script.move(1, to: point(0.7, 0.5), over: 0.3)
            harness.script.liftAll()
            XCTAssertEqual(harness.play(), [])
        }
    }

    func testPlacingAndLiftingFingersOneAtATimeEmitsNothing() {
        for configuration in Self.everyConfiguration {
            var harness = GestureHarness(configuration: configuration)
            harness.script.touchDown(1, at: point(0.4, 0.5))
            harness.script.hold(for: 0.3)
            harness.script.touchDown(2, at: point(0.5, 0.52))
            harness.script.hold(for: 0.3)
            harness.script.lift(1)
            harness.script.hold(for: 0.3)
            harness.script.liftAll()

            for id in 1...4 {
                harness.script.touchDown(id, at: point(0.3 + Double(id) * 0.1, 0.5))
                harness.script.hold(for: 0.3)
            }
            for id in (1...4).reversed() {
                harness.script.lift(id)
                harness.script.hold(for: 0.3)
            }
            XCTAssertEqual(harness.play(), [])
        }
    }

    func testTypingBrushesAtTheBottomEdgeEmitNothing() {
        for configuration in Self.everyConfiguration {
            var harness = GestureHarness(configuration: configuration)
            for round in 0..<4 {
                let drift = Double(round) * 0.01
                harness.script.touchDown(
                    [1: point(0.08 + drift, 0.05), 2: point(0.9 - drift, 0.06)],
                    size: Self.lightContactSize,
                    majorAxis: Self.palmMajorAxis,
                    minorAxis: Self.palmMinorAxis
                )
                harness.script.hold(for: 0.04)
                harness.script.lift(1)
                harness.script.hold(for: 0.02)
                harness.script.liftAll()
                harness.script.wait(0.12)
            }
            XCTAssertEqual(harness.play(), [])
        }
    }

    func testGesturesPerformedBackToBackAreEachRecognizedOnce() {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.4, 0.5))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(0.5, 0.5))
        harness.script.hold(for: 0.05)
        harness.script.lift(2)
        harness.script.hold(for: 0.016)
        harness.script.liftAll()

        harness.script.touchDown([1: point(0.4, 0.5), 2: point(0.5, 0.55), 3: point(0.6, 0.5)])
        harness.script.hold(for: 0.05)
        harness.script.liftAll()

        harness.script.touchDown([1: point(0.4, 0.4), 2: point(0.5, 0.45), 3: point(0.6, 0.4)])
        harness.script.move([1: point(0.4, 0.6), 2: point(0.5, 0.65), 3: point(0.6, 0.6)], over: 0.15)
        harness.script.liftAll()

        harness.script.touchDown([2: point(0.5, 0.55), 3: point(0.6, 0.5)])
        harness.script.hold(for: 0.1)
        for _ in 0..<2 {
            harness.script.touchDown(1, at: point(0.4, 0.5))
            harness.script.hold(for: 0.05)
            harness.script.lift(1)
            harness.script.hold(for: 0.05)
        }
        harness.script.liftAll()

        harness.script.touchDown([1: point(0.3, 0.5), 2: point(0.4, 0.55), 3: point(0.5, 0.56), 4: point(0.6, 0.5)])
        harness.script.hold(for: 0.05)
        harness.script.liftAll()

        harness.script.touchDown([1: point(0.5, 0.5), 2: point(0.6, 0.55), 3: point(0.7, 0.56), 4: point(0.8, 0.5)])
        harness.script.move([1: point(0.35, 0.5), 2: point(0.45, 0.55), 3: point(0.55, 0.56), 4: point(0.65, 0.5)], over: 0.15)
        harness.script.liftAll()

        harness.script.touchDown([2: point(0.5, 0.55), 3: point(0.58, 0.52)])
        harness.script.hold(for: 0.1)
        harness.script.touchDown(1, at: point(0.4, 0.5))
        harness.script.move(1, to: point(0.4, 0.35), over: 0.1)
        harness.script.hold(for: 0.03)
        harness.script.liftAll()

        XCTAssertEqual(harness.play().trackpadGestures, [
            .oneFixRightTap,
            .threeFingerTap,
            .threeSwipeUp,
            .twoFixIndexDoubleTap,
            .fourFingerTap,
            .fourSwipeLeft,
            .twoFixOneSlideDown,
        ])
    }

    func testSideThumbFlickerNextToRestingFingersIsNotADoubleTap() {
        var harness = GestureHarness()
        harness.script.touchDown([1: point(0.5, 0.5), 2: point(0.6, 0.5)])
        harness.script.hold(for: 0.1)
        harness.script.touchDown(3, at: TouchFrameScript.hiddenSideThumb)
        harness.script.flicker(3, times: 10)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testEveryStepOfTwoFixDoubleTapMustBeARealTouch() {
        let realTaps: [SideThumbStep] = [.land, .lift, .land, .lift]
        for flickeringStep in [nil] + Array(realTaps.indices) {
            var harness = GestureHarness()
            harness.script.touchDown([1: point(0.5, 0.5), 2: point(0.6, 0.5)])
            harness.script.hold(for: 0.1)
            for (index, step) in realTaps.enumerated() {
                harness.script.perform(step, isFlicker: index == flickeringStep, sideThumb: 3)
            }
            let expected: [GestureEvent] = flickeringStep == nil ? [.discrete(.trackpad(.twoFixIndexDoubleTap))] : []
            XCTAssertEqual(harness.play(), expected, "flickering step \(String(describing: flickeringStep))")
        }
    }

    func testSideThumbFlickerRightAfterLandingIsNotAOneFixTap() {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.36, 0.5))
        harness.script.hold(for: 0.2)
        harness.script.perform(.land, isFlicker: false, sideThumb: 3)
        harness.script.perform(.lift, isFlicker: true, sideThumb: 3)
        harness.script.flicker(3, times: 3)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testWindowManipulationToggleTapMustBeARealTouch() {
        let realTap: [SideThumbStep] = [.land, .lift]
        for flickeringSteps in [[], [0], [1], [0, 1]] {
            var harness = GestureHarness()
            _ = harness.enterWindowManipulation()
            XCTAssertEqual(harness.liftSlidingFinger(), [.windowManipulation(.began(.move))])
            for (index, step) in realTap.enumerated() {
                harness.script.perform(step, isFlicker: flickeringSteps.contains(index), sideThumb: 3)
            }
            let expected: [GestureEvent] = flickeringSteps.isEmpty ? [.windowManipulation(.modeChanged(.resize))] : []
            XCTAssertEqual(harness.play(), expected, "flickering steps \(flickeringSteps)")
        }
    }

    func testRealDoubleTapStillWorksBesideAFilteredSideThumb() {
        var harness = GestureHarness()
        harness.script.touchDown([1: point(0.5, 0.5), 2: point(0.6, 0.5), 3: point(0.05, 0.45)])
        harness.script.hold(for: 0.1)
        for _ in 0..<2 {
            harness.script.touchDown(4, at: point(0.4, 0.5))
            harness.script.hold(for: 0.05)
            harness.script.lift(4)
            harness.script.hold(for: 0.05)
        }
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.twoFixIndexDoubleTap))])
    }

    func testFingersRestingOnSecondDeviceAreIgnoredAfterFirstDeviceReleases() {
        var primary = TouchFrameScript()
        primary.touchDown(1, at: point(0.4, 0.5))
        primary.move(1, to: point(0.6, 0.6), over: 0.2)
        primary.liftAll()
        var secondary = TouchFrameScript(startTime: 0.1, deviceID: TouchDeviceID(rawValue: 2))
        secondary.touchDown([1: point(0.4, 0.5), 2: point(0.5, 0.55), 3: point(0.6, 0.5)])
        secondary.hold(for: 0.18)
        secondary.liftAll()
        let frames = (primary.frames + secondary.frames).sorted { $0.timestamp < $1.timestamp }
        var recognizer = TrackpadGestureRecognizer(configuration: makeConfiguration())

        XCTAssertEqual(frames.flatMap { recognizer.process($0) }, [])
    }

    func testSecondDeviceIsUsableAfterItsOwnTouchEnds() {
        var primary = TouchFrameScript()
        primary.touchDown(1, at: point(0.4, 0.5))
        primary.hold(for: 0.2)
        primary.liftAll()
        var secondary = TouchFrameScript(startTime: 0.1, deviceID: TouchDeviceID(rawValue: 2))
        secondary.touchDown(1, at: point(0.4, 0.5))
        secondary.hold(for: 0.2)
        secondary.liftAll()
        secondary.wait(0.1)
        secondary.touchDown([1: point(0.4, 0.5), 2: point(0.5, 0.55), 3: point(0.6, 0.5)])
        secondary.hold(for: 0.05)
        secondary.liftAll()
        let frames = (primary.frames + secondary.frames).sorted { $0.timestamp < $1.timestamp }
        var recognizer = TrackpadGestureRecognizer(configuration: makeConfiguration())

        XCTAssertEqual(frames.flatMap { recognizer.process($0) }, [.discrete(.trackpad(.threeFingerTap))])
    }

    func testInterleavedPointingOnTwoDevicesEmitsNothing() {
        var primary = TouchFrameScript()
        primary.touchDown(1, at: point(0.3, 0.5))
        primary.move(1, to: point(0.6, 0.6), over: 0.3)
        primary.liftAll()
        var secondary = TouchFrameScript(startTime: 0.004, deviceID: TouchDeviceID(rawValue: 2))
        secondary.touchDown(1, at: point(0.5, 0.5))
        secondary.hold(for: 0.1)
        secondary.touchDown(2, at: point(0.6, 0.5))
        secondary.hold(for: 0.05)
        secondary.lift(2)
        secondary.hold(for: 0.3)
        secondary.liftAll()
        let frames = (primary.frames + secondary.frames).sorted { $0.timestamp < $1.timestamp }
        var recognizer = TrackpadGestureRecognizer(configuration: makeConfiguration())

        XCTAssertEqual(frames.flatMap { recognizer.process($0) }, [])
    }
}

private enum SideThumbStep {
    case land
    case lift
}

private extension TouchFrameScript {
    static let visibleSideThumb = point(0.1005, 0.5)
    static let hiddenSideThumb = point(0.0995, 0.5)

    mutating func flicker(_ id: Int, times: Int) {
        for _ in 0..<times {
            move(id, to: Self.visibleSideThumb, over: frameInterval)
            move(id, to: Self.hiddenSideThumb, over: frameInterval)
        }
    }

    mutating func perform(_ step: SideThumbStep, isFlicker: Bool, sideThumb id: Int) {
        let isDown = activeFingerIDs.contains(id)
        switch (step, isFlicker) {
        case (.land, false):
            if isDown {
                lift(id)
                hold(for: frameInterval)
            }
            touchDown(id, at: Self.visibleSideThumb)
            hold(for: frameInterval)
        case (.land, true):
            if !isDown {
                touchDown(id, at: Self.hiddenSideThumb)
                hold(for: frameInterval)
            }
            move(id, to: Self.visibleSideThumb, over: frameInterval)
        case (.lift, false):
            lift(id)
            hold(for: frameInterval)
        case (.lift, true):
            move(id, to: Self.hiddenSideThumb, over: frameInterval)
        }
    }
}
