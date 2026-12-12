import XCTest
import GestureCore
import GestureEngine

final class SystemGestureFalsePositiveTests: XCTestCase {
    private static let threeFingers = [1: point(0.4, 0.5), 2: point(0.5, 0.55), 3: point(0.6, 0.5)]
    private static let fourFingers = [1: point(0.3, 0.5), 2: point(0.4, 0.55), 3: point(0.5, 0.56), 4: point(0.6, 0.5)]
    private static let swipes: Set<TrackpadGesture> = [
        .threeSwipeUp, .threeSwipeDown, .threeSwipeLeft, .threeSwipeRight,
        .fourSwipeUp, .fourSwipeDown, .fourSwipeLeft, .fourSwipeRight,
    ]

    func testSimultaneousThreeFingerSwipeEmitsOnlyTheSwipe() {
        XCTAssertEqual(systemSwipe(Self.threeFingers, dx: -0.15, dy: 0), [.threeSwipeLeft])
        XCTAssertEqual(systemSwipe(Self.threeFingers, dx: 0, dy: 0.15), [.threeSwipeUp])
        XCTAssertEqual(systemSwipe(Self.threeFingers, dx: -0.15, dy: 0, configuration: makeConfiguration(excluding: Self.swipes)), [])
        XCTAssertEqual(systemSwipe(Self.threeFingers, dx: 0, dy: 0.15, configuration: makeConfiguration(excluding: Self.swipes)), [])
    }

    func testStaggeredThreeFingerSwipeEmitsOnlyTheSwipe() {
        for configuration in [makeConfiguration(), makeConfiguration(excluding: Self.swipes)] {
            var harness = GestureHarness(configuration: configuration)
            harness.script.touchDown([1: Self.threeFingers[1] ?? point(0, 0), 2: Self.threeFingers[2] ?? point(0, 0)])
            harness.script.hold(for: 0.03)
            harness.script.touchDown(3, at: Self.threeFingers[3] ?? point(0, 0))
            harness.script.move(Self.threeFingers.mapValues { point($0.x - 0.15, $0.y) }, over: 0.15)
            harness.script.liftAll()
            let expected: [GestureEvent] = configuration.availableGestures.contains(.trackpad(.threeSwipeLeft))
                ? [.discrete(.trackpad(.threeSwipeLeft))]
                : []
            XCTAssertEqual(harness.play(), expected)
        }
    }

    func testFourFingerSwipeLandingOneFingerPerFrameEmitsOnlyTheSwipe() {
        XCTAssertEqual(systemSwipe(Self.fourFingers, dx: 0, dy: 0.15, landingOneByOne: true), [.fourSwipeUp])
        XCTAssertEqual(systemSwipe(Self.fourFingers, dx: 0.15, dy: 0, landingOneByOne: true), [.fourSwipeRight])
        XCTAssertEqual(
            systemSwipe(Self.fourFingers, dx: 0, dy: 0.15, landingOneByOne: true, configuration: makeConfiguration(excluding: Self.swipes)),
            []
        )
    }

    func testFourAndFiveFingerPinchesEmitNothing() {
        var four = GestureHarness()
        four.script.touchDown(Self.fourFingers)
        four.script.move(Self.fourFingers.mapValues { point(($0.x + 0.45) / 2, ($0.y + 0.53) / 2) }, over: 0.2)
        four.script.liftAll()
        XCTAssertEqual(four.play(), [])

        let fiveFingers = Self.fourFingers.merging([5: point(0.45, 0.2)]) { first, _ in first }
        var five = GestureHarness()
        five.script.touchDown(fiveFingers)
        five.script.move(fiveFingers.mapValues { point(($0.x + 0.45) / 2, ($0.y + 0.45) / 2) }, over: 0.2)
        five.script.liftAll()
        XCTAssertEqual(five.play(), [])
    }

    func testTwoFingerScrollIsNeitherDrawingNorSideScroll() {
        let configuration = drawingConfiguration(oneFinger: true)
        let scrolls: [[Int: TouchPoint]] = [
            [1: point(0.45, 0.7), 2: point(0.55, 0.7)],
            [1: point(0.35, 0.7), 2: point(0.65, 0.7)],
            [1: point(0.05, 0.7), 2: point(0.17, 0.7)],
            [1: point(0.83, 0.7), 2: point(0.95, 0.7)],
        ]
        for fingers in scrolls {
            for isStaggered in [false, true] {
                var harness = GestureHarness(configuration: configuration)
                if isStaggered {
                    harness.script.touchDown(1, at: fingers[1] ?? point(0, 0))
                    harness.script.hold(for: 0.1)
                    harness.script.touchDown(2, at: fingers[2] ?? point(0, 0))
                } else {
                    harness.script.touchDown(fingers)
                }
                harness.script.move(fingers.mapValues { point($0.x, $0.y - 0.4) }, over: 0.3)
                harness.script.liftAll()
                XCTAssertEqual(harness.play(), [], "\(fingers) staggered \(isStaggered)")
            }
        }
    }

    private func systemSwipe(
        _ fingers: [Int: TouchPoint],
        dx: Double,
        dy: Double,
        landingOneByOne: Bool = false,
        configuration: GestureRecognizerConfiguration = makeConfiguration()
    ) -> [TrackpadGesture] {
        var harness = GestureHarness(configuration: configuration)
        if landingOneByOne {
            for (id, position) in fingers.sorted(by: { $0.key < $1.key }) {
                harness.script.touchDown(id, at: position)
            }
        } else {
            harness.script.touchDown(fingers)
        }
        harness.script.move(fingers.mapValues { point($0.x + dx, $0.y + dy) }, over: 0.15)
        harness.script.liftAll()
        let events = harness.play()
        XCTAssertEqual(events.count, events.trackpadGestures.count)
        XCTAssertNil(harness.recognizer.nextDeadline)
        return events.trackpadGestures
    }
}
