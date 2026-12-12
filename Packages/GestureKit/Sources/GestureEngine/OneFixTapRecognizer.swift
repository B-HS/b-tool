import Foundation
import GestureCore

struct OneFixTapRecognizer: Sendable {
    private struct Candidate: Sendable {
        let fixedID: Int
        let fixedStart: TouchPoint
        let tappingID: Int
        let tappingStart: TouchPoint
        let tappingLandingTime: TimeInterval
        var tappingPeakSize: Double
    }

    private var candidate: Candidate?
    private var lastRecognitionTime: TimeInterval?

    func isClaimingClick(at timestamp: TimeInterval, thresholds: GestureThresholds) -> Bool {
        if let candidate, timestamp - candidate.tappingLandingTime <= thresholds.tapDuration {
            return true
        }
        guard let lastRecognitionTime else {
            return false
        }
        return timestamp - lastRecognitionTime <= GestureThresholds.oneFixTapClickSuppressionWindow
    }

    mutating func step(_ context: RecognitionContext) -> TrackpadGesture? {
        guard let candidate else {
            candidate = Self.start(context)
            return nil
        }
        self.candidate = nil
        return follow(candidate, context)
    }

    private mutating func follow(_ candidate: Candidate, _ context: RecognitionContext) -> TrackpadGesture? {
        let frame = context.frame
        guard context.timestamp - candidate.tappingLandingTime <= context.thresholds.tapDuration else {
            return nil
        }
        if frame.count == 2, let fixed = frame.finger(candidate.fixedID), let tapping = frame.finger(candidate.tappingID) {
            guard fixed.position.distance(to: candidate.fixedStart) < GestureThresholds.stationaryTolerance,
                  tapping.position.distance(to: candidate.tappingStart) < GestureThresholds.stationaryTolerance else {
                return nil
            }
            var continued = candidate
            continued.tappingPeakSize = max(candidate.tappingPeakSize, tapping.peakSize)
            self.candidate = continued
            return nil
        }
        guard frame.count == 1, frame.fingers[0].id == candidate.fixedID, context.hasLiftedFinger,
              candidate.tappingPeakSize > context.thresholds.minimumNewContactSize else {
            return nil
        }
        lastRecognitionTime = context.timestamp
        let isTappingBeforeFixed = candidate.tappingStart.diagonalRank < candidate.fixedStart.diagonalRank
        return (isTappingBeforeFixed == (context.handedness == .right)) ? .oneFixLeftTap : .oneFixRightTap
    }

    private static func start(_ context: RecognitionContext) -> Candidate? {
        let frame = context.frame
        guard context.fingerCountChanged(from: 1, to: 2),
              let fixed = frame.finger(context.previous.fingers[0].id),
              let tapping = frame.fingers.first(where: { $0.id != fixed.id }),
              tapping.landingTime - fixed.landingTime >= GestureThresholds.oneFixTapMinimumRestDuration,
              tapping.position.distance(to: fixed.position) < GestureThresholds.oneFixTapMaximumFingerDistance else {
            return nil
        }
        if context.characterRecognition.isEnabled,
           abs(tapping.position.x - fixed.position.x) > context.thresholds.indexRingDistance {
            return nil
        }
        return Candidate(
            fixedID: fixed.id,
            fixedStart: fixed.position,
            tappingID: tapping.id,
            tappingStart: tapping.position,
            tappingLandingTime: tapping.landingTime,
            tappingPeakSize: tapping.peakSize
        )
    }
}
