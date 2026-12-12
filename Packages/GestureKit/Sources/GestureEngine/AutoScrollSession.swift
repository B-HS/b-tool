import Foundation
import GestureCore

struct AutoScrollSession: Sendable {
    struct Step: Sendable {
        var events: [GestureEvent] = []
        var isFinished = false
    }

    private let baselineY: Double
    private var lastEmissionTime: TimeInterval
    private var hasLeftDeadZone = false
    private var verticalPixels = 0.0

    static func startingEdge(_ context: RecognitionContext) -> SideScrollEdge? {
        guard context.fingerCountRose(to: TrackpadGesture.leftSideScroll.fingerCount),
              context.frame.fingers.allSatisfy({ $0.phase != .breakTouch }) else {
            return nil
        }
        let xs = context.frame.fingers.map { context.surfacePosition(of: $0).x }
        if xs.allSatisfy({ $0 < GestureThresholds.sideScrollEdgeBand }) {
            return .left
        }
        if xs.allSatisfy({ $0 > 1 - GestureThresholds.sideScrollEdgeBand }) {
            return .right
        }
        return nil
    }

    init(_ context: RecognitionContext) {
        baselineY = Self.meanY(context.frame)
        lastEmissionTime = context.timestamp
    }

    func allows(_ scroll: ScrollSample) -> Bool {
        scroll.verticalDelta * verticalPixels > 0
    }

    mutating func step(_ context: RecognitionContext) -> Step {
        guard context.frame.count == TrackpadGesture.leftSideScroll.fingerCount else {
            return Step(events: [.autoScroll(.ended)], isFinished: true)
        }
        let travel = Self.meanY(context.frame) - baselineY
        let pixels = GestureThresholds.autoScrollPixelsPerCubedTravel * travel * travel * travel
        hasLeftDeadZone = hasLeftDeadZone || abs(pixels) >= GestureThresholds.autoScrollDeadZonePixels
        verticalPixels = hasLeftDeadZone ? pixels : 0
        guard verticalPixels != 0,
              context.timestamp - lastEmissionTime >= GestureThresholds.autoScrollMinimumInterval else {
            return Step()
        }
        lastEmissionTime = context.timestamp
        return Step(events: [.autoScroll(.changed(verticalPixels: verticalPixels))])
    }

    private static func meanY(_ frame: PreparedFrame) -> Double {
        TouchPoint.mean(of: frame.fingers.map(\.position)).y
    }
}
