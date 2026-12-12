import XCTest
import GestureCore
import GestureEngine

final class SideScrollTests: XCTestCase {
    private static let leftEdgeFingers = [1: point(0.04, 0.4), 2: point(0.05, 0.6)]
    private static let rightEdgeFingers = [1: point(0.95, 0.4), 2: point(0.96, 0.6)]
    private static let minimumChangeInterval: TimeInterval = 0.01
    private static let pixelsPerCubedTravel = 400.0

    func testLeftSideScrollBeginsChangesAtIntervalsAndEndsOnce() throws {
        var harness = GestureHarness()
        harness.script.touchDown(Self.leftEdgeFingers)
        harness.script.move(Self.moved(Self.leftEdgeFingers, by: 0.2), over: 0.2)
        harness.script.hold(for: 0.1)
        harness.script.liftAll()
        let timeline = playFrameByFrame(&harness)
        let events = timeline.flatMap(\.events)

        XCTAssertEqual(events.autoScrollEvents.first, .began(.left))
        XCTAssertEqual(events.autoScrollEvents.last, .ended)
        XCTAssertEqual(events.autoScrollEvents.filter { $0 == .ended }.count, 1)
        XCTAssertEqual(events.count, events.autoScrollEvents.count)
        let changes = timeline.flatMap { entry in
            entry.events.autoScrollEvents.compactMap { event -> (TimeInterval, Double)? in
                guard case .changed(let pixels) = event else {
                    return nil
                }
                return (entry.timestamp, pixels)
            }
        }
        XCTAssertGreaterThan(changes.count, 5)
        XCTAssertTrue(changes.allSatisfy { $0.1 > 0 })
        let beganTime = try XCTUnwrap(timeline.first { $0.events.autoScrollEvents.contains(.began(.left)) }?.timestamp)
        let changeTimes = [beganTime] + changes.map(\.0)
        for (previous, next) in zip(changeTimes, changeTimes.dropFirst()) {
            XCTAssertGreaterThanOrEqual(next - previous, Self.minimumChangeInterval - 1e-9)
        }
        let heldValues = changes.suffix(3).map(\.1)
        XCTAssertEqual(heldValues.first ?? 0, Self.pixelsPerCubedTravel * 0.2 * 0.2 * 0.2, accuracy: 1e-6)
        XCTAssertEqual(Set(heldValues).count, 1)
    }

    func testRightSideScrollDownwardScrollsTowardBottom() {
        var harness = GestureHarness()
        harness.script.touchDown(Self.rightEdgeFingers)
        harness.script.move(Self.moved(Self.rightEdgeFingers, by: -0.2), over: 0.2)
        harness.script.liftAll()
        let events = harness.play().autoScrollEvents
        XCTAssertEqual(events.first, .began(.right))
        XCTAssertEqual(events.last, .ended)
        let changes = events.compactMap { event -> Double? in
            guard case .changed(let pixels) = event else {
                return nil
            }
            return pixels
        }
        XCTAssertFalse(changes.isEmpty)
        XCTAssertTrue(changes.allSatisfy { $0 < 0 })
    }

    func testDeadZoneHoldsUntilCrossedOnce() {
        var harness = GestureHarness()
        harness.script.touchDown(Self.leftEdgeFingers)
        harness.script.move(Self.moved(Self.leftEdgeFingers, by: 0.05), over: 0.1)
        XCTAssertEqual(harness.play().autoScrollEvents, [.began(.left)])
        harness.script.move(Self.moved(Self.leftEdgeFingers, by: 0.1), over: 0.05)
        harness.script.move(Self.moved(Self.leftEdgeFingers, by: 0.02), over: 0.05)
        harness.script.hold(for: 0.03)
        let events = harness.play().autoScrollEvents
        guard case .changed(let lastPixels) = events.last else {
            return XCTFail("Expected a change after leaving the dead zone, got \(events)")
        }
        XCTAssertEqual(lastPixels, Self.pixelsPerCubedTravel * 0.02 * 0.02 * 0.02, accuracy: 1e-9)
    }

    func testUnavailableSideScrollDoesNotStart() {
        var harness = GestureHarness(configuration: makeConfiguration(excluding: [.leftSideScroll]))
        harness.script.touchDown(Self.leftEdgeFingers)
        harness.script.move(Self.moved(Self.leftEdgeFingers, by: 0.2), over: 0.2)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testFingersThatAreNotBothAtTheEdgeDoNotStart() {
        var harness = GestureHarness()
        harness.script.touchDown([1: point(0.04, 0.4), 2: point(0.15, 0.6)])
        harness.script.move([1: point(0.04, 0.6), 2: point(0.15, 0.8)], over: 0.2)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testAutoScrollSurvivesAvailabilityChangeUntilDisabled() {
        var harness = GestureHarness()
        harness.script.touchDown(Self.leftEdgeFingers)
        harness.script.move(Self.moved(Self.leftEdgeFingers, by: 0.15), over: 0.1)
        XCTAssertEqual(harness.play().autoScrollEvents.first, .began(.left))
        XCTAssertEqual(harness.recognizer.configure(makeConfiguration(excluding: [.leftSideScroll])), [])
        harness.script.hold(for: 0.05)
        XCTAssertFalse(harness.play().autoScrollEvents.isEmpty)
        XCTAssertEqual(harness.recognizer.configure(makeConfiguration(isEnabled: false)), [.autoScroll(.ended)])
        XCTAssertEqual(harness.recognizer.configure(makeConfiguration()), [])
        harness.script.hold(for: 0.05)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testResetAndThirdFingerEndAutoScroll() {
        var harness = GestureHarness()
        harness.script.touchDown(Self.leftEdgeFingers)
        _ = harness.play()
        XCTAssertEqual(harness.recognizer.reset(), [.autoScroll(.ended)])
        XCTAssertEqual(harness.recognizer.reset(), [])
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])

        harness.script.touchDown(Self.leftEdgeFingers)
        harness.script.hold(for: 0.02)
        harness.script.touchDown(3, at: point(0.3, 0.5))
        XCTAssertEqual(harness.play().autoScrollEvents, [.began(.left), .ended])
    }

    func testWindowManipulationEntryEndsAutoScrollFirst() {
        var harness = GestureHarness()
        harness.script.touchDown(1, at: point(0.03, 0.4))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(0.07, 0.45))
        harness.script.move(2, to: point(0.07, 0.3), over: 0.1)
        harness.script.lift(2)
        harness.script.hold(for: 0.016)
        let events = harness.play()
        XCTAssertEqual(events.autoScrollEvents.first, .began(.left))
        XCTAssertEqual(events.autoScrollEvents.filter { $0 == .ended }.count, 1)
        XCTAssertEqual(events.windowManipulationEvents, [.began(.move)])
        let endedIndex = events.firstIndex(of: .autoScroll(.ended)) ?? events.endIndex
        let beganIndex = events.firstIndex(of: .windowManipulation(.began(.move))) ?? events.startIndex
        XCTAssertLessThan(endedIndex, beganIndex)
    }

    func testLeftHandedModeKeepsPhysicalEdge() {
        var harness = GestureHarness(configuration: makeConfiguration(parameters: RecognitionParameters(handedness: .left)))
        harness.script.touchDown(Self.leftEdgeFingers)
        harness.script.liftAll()
        XCTAssertEqual(harness.play().autoScrollEvents, [.began(.left), .ended])
    }

    func testScrollAgainstOrWithoutAutoScrollDirectionIsSuppressed() {
        var harness = GestureHarness()
        harness.script.touchDown(Self.leftEdgeFingers)
        _ = harness.play()
        XCTAssertEqual(scroll(&harness, vertical: 3), .suppress)

        harness.script.move(Self.moved(Self.leftEdgeFingers, by: 0.15), over: 0.1)
        _ = harness.play()
        XCTAssertEqual(scroll(&harness, vertical: 3), .pass)
        XCTAssertEqual(scroll(&harness, vertical: -3), .suppress)
        XCTAssertEqual(scroll(&harness, vertical: 0, horizontal: 2), .suppress)

        harness.script.liftAll()
        _ = harness.play()
        XCTAssertEqual(scroll(&harness, vertical: -3), .pass)
    }

    func testScrollDuringThreeFingerContactIsSuppressedOnlyWhenSwipesAreAvailable() {
        let threeFingers = [1: point(0.4, 0.5), 2: point(0.5, 0.55), 3: point(0.6, 0.5)]
        var harness = GestureHarness()
        harness.script.touchDown(threeFingers)
        _ = harness.play()
        XCTAssertEqual(scroll(&harness, vertical: 3), .suppress)
        XCTAssertEqual(scroll(&harness, vertical: 3, isContinuous: false), .pass)
        harness.script.lift(3)
        harness.script.hold(for: 0.008)
        _ = harness.play()
        XCTAssertEqual(scroll(&harness, vertical: 3), .pass)

        var withoutSwipes = GestureHarness(
            configuration: makeConfiguration(excluding: [.threeSwipeUp, .threeSwipeDown, .threeSwipeLeft, .threeSwipeRight])
        )
        withoutSwipes.script.touchDown(threeFingers)
        _ = withoutSwipes.play()
        XCTAssertEqual(scroll(&withoutSwipes, vertical: 3), .pass)
    }

    func testScrollAssessmentDoesNotSettleDeadlinesOrMoveTime() throws {
        var harness = GestureHarness()
        for (id, position) in [1: point(0.3, 0.5), 2: point(0.4, 0.55), 3: point(0.5, 0.56), 4: point(0.6, 0.5)].sorted(by: { $0.key < $1.key }) {
            harness.script.touchDown(id, at: position)
        }
        harness.script.hold(for: 0.03)
        harness.script.liftAll()
        _ = harness.play()
        let deadline = try XCTUnwrap(harness.recognizer.nextDeadline)
        XCTAssertEqual(
            harness.recognizer.assessScroll(ScrollSample(timestamp: deadline + 1, verticalDelta: 1, horizontalDelta: 0, isContinuous: true)),
            .pass
        )
        XCTAssertEqual(harness.recognizer.nextDeadline, deadline)
        XCTAssertEqual(harness.recognizer.advance(to: deadline), [.discrete(.trackpad(.fourFingerTap))])
    }

    private func scroll(
        _ harness: inout GestureHarness,
        vertical: Double,
        horizontal: Double = 0,
        isContinuous: Bool = true
    ) -> InputDisposition {
        harness.recognizer.assessScroll(ScrollSample(
            timestamp: harness.lastFrameTime,
            verticalDelta: vertical,
            horizontalDelta: horizontal,
            isContinuous: isContinuous
        ))
    }

    private func playFrameByFrame(_ harness: inout GestureHarness) -> [(timestamp: TimeInterval, events: [GestureEvent])] {
        let frames = harness.script.frames
        return frames.map { frame in
            (frame.timestamp, harness.recognizer.process(frame))
        }
    }

    private static func moved(_ fingers: [Int: TouchPoint], by verticalTravel: Double) -> [Int: TouchPoint] {
        fingers.mapValues { point($0.x, $0.y + verticalTravel) }
    }
}
