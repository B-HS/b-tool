import XCTest
import GestureCore
import GestureEngine

final class RecognizerPerformanceTests: XCTestCase {
    private static let frameCount = 10_000
    private static let fingerIDs = 1...5
    private static let moveDuration: TimeInterval = 0.1
    private static let maximumAverageCostPerFrame = Duration.microseconds(800)

    func testTenThousandFiveFingerFramesStayFarBelowTheFrameInterval() {
        var random = SeededNoise(seed: 7)
        var script = TouchFrameScript()
        script.touchDown(Dictionary(uniqueKeysWithValues: Self.fingerIDs.map { ($0, Self.handPosition($0, &random)) }))
        while script.frames.count < Self.frameCount {
            script.move(Dictionary(uniqueKeysWithValues: Self.fingerIDs.map { ($0, Self.handPosition($0, &random)) }), over: Self.moveDuration)
        }
        let frames = Array(script.frames.prefix(Self.frameCount))
        XCTAssertTrue(frames.allSatisfy { $0.contacts.count == Self.fingerIDs.count })

        var recognizer = TrackpadGestureRecognizer(configuration: drawingConfiguration(oneFinger: true))
        let clock = ContinuousClock()
        var slowestFrame = Duration.zero
        let total = clock.measure {
            for frame in frames {
                let start = clock.now
                _ = recognizer.process(frame)
                slowestFrame = max(slowestFrame, start.duration(to: clock.now))
            }
        }
        let average = total / Self.frameCount
        print("RecognizerPerformance frames=\(Self.frameCount) fingers=\(Self.fingerIDs.count) total=\(total) average=\(average) slowest=\(slowestFrame)")
        XCTAssertLessThan(average, Self.maximumAverageCostPerFrame)
    }

    private static func handPosition(_ id: Int, _ random: inout SeededNoise) -> TouchPoint {
        point(0.15 + Double(id) * 0.13 + random.next(amplitude: 0.05), 0.5 + random.next(amplitude: 0.25))
    }
}
