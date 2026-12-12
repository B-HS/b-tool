import Foundation
import GestureCore

struct OneFixSlideDetector: Sendable {
    private struct Attempt: Sendable {
        let fixedID: Int
        let fixedStart: TouchPoint
        let slidingID: Int
        let slidingStart: TouchPoint
        let startTime: TimeInterval
    }

    private var attempt: Attempt?

    mutating func step(_ context: RecognitionContext) -> WindowManipulationMode? {
        guard let attempt else {
            attempt = Self.start(context)
            return nil
        }
        let frame = context.frame
        guard frame.count == 2, !context.isButtonPressed,
              context.timestamp - attempt.startTime <= context.thresholds.oneFixSlideDuration,
              let fixed = frame.finger(attempt.fixedID), let sliding = frame.finger(attempt.slidingID),
              fixed.position.distance(to: attempt.fixedStart) < GestureThresholds.oneFixSlideFixedFingerTolerance else {
            self.attempt = nil
            return nil
        }
        let travel = sliding.position - attempt.slidingStart
        guard travel.length >= GestureThresholds.oneFixSlideMinimumTravel else {
            return nil
        }
        self.attempt = nil
        let spread = attempt.slidingStart - attempt.fixedStart
        guard spread.dx > 0, abs(travel.cosine(with: spread)) <= GestureThresholds.oneFixSlideMaximumAxisCosine else {
            return nil
        }
        return travel.dy < 0 ? .move : .resize
    }

    private static func start(_ context: RecognitionContext) -> Attempt? {
        let ordered = context.frame.byDiagonalRank
        guard context.fingerCountChanged(from: 1, to: 2),
              context.frame.finger(context.previous.fingers[0].id) != nil,
              ordered[0].position.distance(to: ordered[1].position) <= GestureThresholds.oneFixSlideMaximumFingerDistance else {
            return nil
        }
        return Attempt(
            fixedID: ordered[0].id,
            fixedStart: ordered[0].position,
            slidingID: ordered[1].id,
            slidingStart: ordered[1].position,
            startTime: context.timestamp
        )
    }
}
