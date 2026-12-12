import Foundation
import GestureCore

struct MultiFingerTapRecognizer: Sendable {
    struct Recognition: Hashable, Sendable {
        let possibleSequentialTouch: TrackpadGesture?
    }

    private struct Candidate: Sendable {
        let fingerIDs: Set<Int>
        let startTime: TimeInterval
        let possibleSequentialTouch: TrackpadGesture?
    }

    let fingerCount: Int
    private var candidate: Candidate?

    init(fingerCount: Int) {
        self.fingerCount = fingerCount
    }

    mutating func step(_ context: RecognitionContext) -> Recognition? {
        let frame = context.frame
        if let candidate {
            let isIntact = frame.count <= fingerCount && frame.fingers.allSatisfy { finger in
                candidate.fingerIDs.contains(finger.id)
                    && finger.position.distance(to: finger.landingPosition) < GestureThresholds.stationaryTolerance
            }
            if !isIntact {
                self.candidate = nil
            } else if frame.count <= 1 {
                self.candidate = nil
                guard context.timestamp - candidate.startTime <= context.thresholds.tapDuration else {
                    return nil
                }
                return Recognition(possibleSequentialTouch: candidate.possibleSequentialTouch)
            }
        }
        if candidate == nil, context.fingerCountRose(to: fingerCount) {
            candidate = Candidate(
                fingerIDs: frame.ids,
                startTime: frame.fingers.map(\.landingTime).min() ?? context.timestamp,
                possibleSequentialTouch: SequentialTouchRecognizer.gesture(forLandingOrder: frame.fingers)
            )
        }
        return nil
    }
}
