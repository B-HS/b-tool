import XCTest
import GestureCore
import GestureEngine

final class RecognizerContractTests: XCTestCase {
    private static let timestampAccuracy = 1e-9

    func testButtonDownAtLastFrameTimestampEndsWindowManipulation() {
        var harness = GestureHarness()
        XCTAssertEqual(harness.enterWindowManipulation(), [])
        XCTAssertEqual(harness.liftSlidingFinger(), [.windowManipulation(.began(.move))])

        XCTAssertEqual(
            harness.click(),
            ClickAssessment(disposition: .suppress, clickGesture: nil, events: [.windowManipulation(.ended)])
        )
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testAdvanceNotLaterThanLatestTimestampChangesNothing() throws {
        var harness = GestureHarness()
        tapFourFingersOneByOne(&harness.script)
        XCTAssertEqual(harness.play(), [])
        let deadline = try XCTUnwrap(harness.recognizer.nextDeadline)
        XCTAssertEqual(deadline, harness.lastFrameTime + 0.125, accuracy: Self.timestampAccuracy)

        XCTAssertEqual(harness.recognizer.advance(to: harness.lastFrameTime), [])
        XCTAssertEqual(harness.recognizer.advance(to: harness.lastFrameTime - 1), [])
        XCTAssertEqual(harness.recognizer.nextDeadline, deadline)
        XCTAssertEqual(harness.recognizer.advance(to: deadline - 0.01), [])
        XCTAssertEqual(harness.recognizer.nextDeadline, deadline)
        XCTAssertEqual(harness.recognizer.advance(to: deadline), [.discrete(.trackpad(.fourFingerTap))])
        XCTAssertNil(harness.recognizer.nextDeadline)
        XCTAssertEqual(harness.recognizer.advance(to: deadline + 1), [])
    }

    func testClickBeforeFirstSingleFingerFrameDropsPendingWindowManipulationSilently() {
        var harness = GestureHarness()
        XCTAssertEqual(harness.enterWindowManipulation(), [])

        XCTAssertEqual(harness.click(), ClickAssessment(disposition: .suppress, clickGesture: nil, events: []))
        XCTAssertEqual(harness.release(), [])
        XCTAssertEqual(harness.liftSlidingFinger(), [])
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testLiftingAllFingersBeforeFirstSingleFingerFrameDropsPendingWindowManipulation() {
        var harness = GestureHarness()
        XCTAssertEqual(harness.enterWindowManipulation(), [])
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])

        harness.script.wait(0.1)
        harness.script.touchDown(3, at: point(0.4, 0.5))
        harness.script.move(3, to: point(0.6, 0.6), over: 0.1)
        XCTAssertEqual(harness.play(), [])
        XCTAssertEqual(harness.click(), ClickAssessment(disposition: .pass, clickGesture: nil, events: []))
        XCTAssertEqual(harness.release(), [])
        harness.script.touchDown(4, at: point(0.75, 0.6))
        harness.script.hold(for: 0.05)
        harness.script.lift(4)
        harness.script.hold(for: 0.016)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.oneFixRightTap))])
    }

    func testConfigureKeepsWindowManipulationUntilRecognitionIsDisabled() {
        var harness = GestureHarness()
        _ = harness.enterWindowManipulation()
        XCTAssertEqual(harness.liftSlidingFinger(), [.windowManipulation(.began(.move))])

        XCTAssertEqual(harness.recognizer.configure(makeConfiguration(excluding: [.oneFixOneSlide])), [])
        harness.script.move(1, to: point(0.6, 0.6), over: 0.1)
        XCTAssertEqual(harness.play(), [])
        XCTAssertEqual(harness.recognizer.configure(makeConfiguration(isEnabled: false)), [.windowManipulation(.ended)])
        XCTAssertEqual(harness.recognizer.configure(makeConfiguration()), [])
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testWindowManipulationEndsOnceByTapAndOnceBySlideAfterToggle() {
        var harness = GestureHarness()
        var events = harness.enterWindowManipulation()
        events += harness.liftSlidingFinger()
        harness.script.liftAll()
        harness.script.wait(0.1)
        harness.script.touchDown(3, at: point(0.5, 0.5))
        harness.script.hold(for: 0.05)
        harness.script.lift(3)
        events += harness.play()

        events += harness.enterWindowManipulation()
        events += harness.liftSlidingFinger()
        harness.script.touchDown(3, at: point(0.55, 0.55))
        harness.script.hold(for: 0.05)
        harness.script.lift(3)
        harness.script.hold(for: 0.016)
        harness.script.touchDown(4, at: point(0.5, 0.5))
        harness.script.move(4, to: point(0.5, 0.35), over: 0.1)
        harness.script.liftAll()
        events += harness.play()

        XCTAssertEqual(events, [
            .windowManipulation(.began(.move)),
            .windowManipulation(.ended),
            .windowManipulation(.began(.move)),
            .windowManipulation(.modeChanged(.resize)),
            .windowManipulation(.ended),
        ])
    }

    func testUpwardEntrySlideBeginsResize() {
        var harness = GestureHarness()
        XCTAssertEqual(harness.enterWindowManipulation(slidingDown: false), [])
        XCTAssertEqual(harness.liftSlidingFinger(), [.windowManipulation(.began(.resize))])
    }

    func testCancelAndResetEndOnlyBegunWindowManipulation() {
        var harness = GestureHarness()
        _ = harness.enterWindowManipulation()
        XCTAssertEqual(harness.recognizer.cancelWindowManipulation(at: harness.lastFrameTime), [])
        XCTAssertEqual(harness.liftSlidingFinger(), [.windowManipulation(.began(.move))])
        XCTAssertEqual(harness.recognizer.cancelWindowManipulation(at: harness.lastFrameTime), [.windowManipulation(.ended)])
        XCTAssertEqual(harness.recognizer.cancelWindowManipulation(at: harness.lastFrameTime), [])
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])

        _ = harness.enterWindowManipulation()
        XCTAssertEqual(harness.liftSlidingFinger(), [.windowManipulation(.began(.move))])
        XCTAssertEqual(harness.recognizer.reset(), [.windowManipulation(.ended)])
        XCTAssertEqual(harness.recognizer.reset(), [])
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testDisablingDuringPendingWindowManipulationEmitsNothing() {
        var harness = GestureHarness()
        _ = harness.enterWindowManipulation()
        XCTAssertEqual(harness.recognizer.configure(makeConfiguration(isEnabled: false)), [])
        XCTAssertEqual(harness.recognizer.configure(makeConfiguration()), [])
        XCTAssertEqual(harness.liftSlidingFinger(), [])
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testUnavailableOneFixOneSlideDoesNotEnterWindowManipulation() {
        var harness = GestureHarness(configuration: makeConfiguration(excluding: [.oneFixOneSlide]))
        XCTAssertEqual(harness.enterWindowManipulation(), [])
        XCTAssertEqual(harness.liftSlidingFinger(), [])
        XCTAssertEqual(harness.click().disposition, .pass)
    }

    func testPendingDeadlineSettlesBeforeTheNextFrameOrClick() throws {
        var harness = GestureHarness()
        tapFourFingersOneByOne(&harness.script)
        _ = harness.play()
        let deadline = try XCTUnwrap(harness.recognizer.nextDeadline)
        harness.script.wait(deadline - harness.lastFrameTime)
        XCTAssertGreaterThanOrEqual(harness.script.currentTime, deadline)
        harness.script.touchDown(1, at: point(0.5, 0.5))
        XCTAssertEqual(harness.play(), [.discrete(.trackpad(.fourFingerTap))])
        harness.script.liftAll()
        _ = harness.play()

        tapFourFingersOneByOne(&harness.script)
        _ = harness.play()
        let secondDeadline = try XCTUnwrap(harness.recognizer.nextDeadline)
        let assessment = harness.recognizer.buttonDown(PhysicalClick(button: .left, timestamp: secondDeadline))
        XCTAssertEqual(assessment, ClickAssessment(
            disposition: .pass,
            clickGesture: nil,
            events: [.discrete(.trackpad(.fourFingerTap))]
        ))
    }

    func testFramesRepeatingThePreviousTimestampAreProcessedNormally() throws {
        var script = TouchFrameScript()
        script.touchDown(1, at: point(0.4, 0.5))
        script.hold(for: 0.1)
        script.touchDown(2, at: point(0.55, 0.5))
        script.hold(for: 0.05)
        script.lift(2)
        script.hold(for: 0.016)
        script.liftAll()
        var oneFixFrames = script.frames
        for index in oneFixFrames.indices.dropFirst() where index.isMultiple(of: 2) {
            oneFixFrames[index].timestamp = oneFixFrames[index - 1].timestamp
        }
        var recognizer = TrackpadGestureRecognizer(configuration: makeConfiguration())
        XCTAssertEqual(oneFixFrames.flatMap { recognizer.process($0) }, [.discrete(.trackpad(.oneFixRightTap))])

        tapFourFingersOneByOne(&script)
        let repeatedFrames = script.frames.dropFirst(oneFixFrames.count).flatMap { [$0, $0] }
        XCTAssertEqual(repeatedFrames.flatMap { recognizer.process($0) }, [])
        let lastTimestamp = try XCTUnwrap(repeatedFrames.last?.timestamp)
        let deadline = try XCTUnwrap(recognizer.nextDeadline)
        XCTAssertGreaterThan(deadline, lastTimestamp)
        XCTAssertEqual(recognizer.advance(to: lastTimestamp), [])
        XCTAssertEqual(recognizer.advance(to: deadline), [.discrete(.trackpad(.fourFingerTap))])
    }

    private func tapFourFingersOneByOne(_ script: inout TouchFrameScript) {
        script.touchDown(1, at: point(0.3, 0.5))
        script.touchDown(2, at: point(0.4, 0.52))
        script.touchDown(3, at: point(0.5, 0.53))
        script.touchDown(4, at: point(0.6, 0.5))
        script.hold(for: 0.05)
        script.liftAll()
    }
}
