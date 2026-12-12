import Foundation
import GestureCore

struct OneFixTwoSlideRecognizer: Sendable {
    private struct Anchor: Sendable {
        let fixedID: Int
        let fixedStart: TouchPoint
        let slidingStarts: [Int: TouchPoint]
        let slidingMeanStart: TouchPoint
    }

    private enum Phase: Sendable {
        case awaitingAnchor
        case suspectingThumb(since: TimeInterval)
        case tracking(Anchor)
        case inactive
    }

    private var phase = Phase.awaitingAnchor

    mutating func step(_ context: RecognitionContext) -> TrackpadGesture? {
        let frame = context.frame
        if frame.count <= 1 {
            phase = .awaitingAnchor
            return nil
        }
        if case .inactive = phase {
            return nil
        }
        if frame.count == 4 {
            let isThumbLikely = Self.fixedFingerGap(in: frame) >= GestureThresholds.oneFixTwoSlideFourFingerThumbGap
            phase = isThumbLikely ? .inactive : .awaitingAnchor
            return nil
        }
        switch phase {
        case .suspectingThumb(let since):
            if context.timestamp - since > context.thresholds.tapDuration {
                phase = .inactive
            }
            return nil
        case .tracking(let anchor):
            return follow(anchor, context)
        case .awaitingAnchor, .inactive:
            if frame.count == 3 {
                phase = Self.anchor(frame, at: context.timestamp)
            }
            return nil
        }
    }

    private mutating func follow(_ anchor: Anchor, _ context: RecognitionContext) -> TrackpadGesture? {
        let frame = context.frame
        let sliding = anchor.slidingStarts.keys.compactMap { frame.finger($0) }
        guard frame.count == 3, sliding.count == 2, let fixed = frame.finger(anchor.fixedID) else {
            phase = .awaitingAnchor
            return nil
        }
        guard fixed.position.distance(to: anchor.fixedStart) < GestureThresholds.stationaryTolerance else {
            phase = .inactive
            return nil
        }
        let meanTravel = TouchPoint.mean(of: sliding.map(\.position)) - anchor.slidingMeanStart
        let isEachFingerSliding = sliding.allSatisfy { finger in
            anchor.slidingStarts[finger.id].map {
                finger.position.distance(to: $0) >= GestureThresholds.oneFixTwoSlideFingerTravel
            } ?? false
        }
        guard meanTravel.length >= GestureThresholds.oneFixTwoSlideMeanTravel, isEachFingerSliding else {
            return nil
        }
        phase = .inactive
        return Self.gesture(isUp: meanTravel.dy > 0, isPressed: context.isButtonPressed)
    }

    private static func anchor(_ frame: PreparedFrame, at timestamp: TimeInterval) -> Phase {
        guard fixedFingerGap(in: frame) < GestureThresholds.oneFixTwoSlideThumbGap else {
            return .suspectingThumb(since: timestamp)
        }
        let ordered = frame.byDiagonalRank
        let sliding = ordered.dropFirst()
        return .tracking(Anchor(
            fixedID: ordered[0].id,
            fixedStart: ordered[0].position,
            slidingStarts: Dictionary(uniqueKeysWithValues: sliding.map { ($0.id, $0.position) }),
            slidingMeanStart: TouchPoint.mean(of: sliding.map(\.position))
        ))
    }

    private static func fixedFingerGap(in frame: PreparedFrame) -> Double {
        let ordered = frame.byDiagonalRank
        let othersMean = TouchPoint.mean(of: ordered.dropFirst().map(\.position))
        return abs(othersMean.x - ordered[0].position.x)
    }

    private static func gesture(isUp: Bool, isPressed: Bool) -> TrackpadGesture {
        switch (isUp, isPressed) {
        case (true, false):
            .oneFixTwoSlideUp
        case (false, false):
            .oneFixTwoSlideDown
        case (true, true):
            .oneFixPressTwoSlideUp
        case (false, true):
            .oneFixPressTwoSlideDown
        }
    }
}
