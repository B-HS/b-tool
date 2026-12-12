import Foundation
import GestureCore

struct ThreeFingerPinchRecognizer: Sendable {
    private struct Anchor: Sendable {
        let fingerIDs: Set<Int>
        let leftID: Int
        let rightID: Int
        let left: TouchPoint
        let right: TouchPoint

        init(_ frame: PreparedFrame) {
            let ordered = frame.byDiagonalRank
            fingerIDs = frame.ids
            leftID = ordered[0].id
            rightID = ordered[ordered.count - 1].id
            left = ordered[0].position
            right = ordered[ordered.count - 1].position
        }
    }

    private var anchor: Anchor?
    private var lastGesture: TrackpadGesture?

    mutating func step(_ context: RecognitionContext) -> TrackpadGesture? {
        let frame = context.frame
        guard frame.count == TrackpadGesture.threeFingerPinchIn.fingerCount else {
            anchor = nil
            lastGesture = nil
            return nil
        }
        guard let anchor, anchor.fingerIDs == frame.ids,
              let left = frame.finger(anchor.leftID), let right = frame.finger(anchor.rightID) else {
            self.anchor = Anchor(frame)
            lastGesture = nil
            return nil
        }
        let leftTravel = left.position - anchor.left
        let rightTravel = right.position - anchor.right
        let spreadChange = (right.position - left.position).squaredLength - (anchor.right - anchor.left).squaredLength
        guard leftTravel.cosine(with: rightTravel) < GestureThresholds.pinchMaximumOuterFingerCosine,
              leftTravel.length > GestureThresholds.pinchLeftFingerMinimumTravel,
              rightTravel.length > GestureThresholds.pinchRightFingerMinimumTravel,
              abs(spreadChange) > context.thresholds.pinchSquaredSpreadChange else {
            return nil
        }
        let gesture: TrackpadGesture = spreadChange > 0 ? .threeFingerPinchOut : .threeFingerPinchIn
        guard gesture != lastGesture else {
            return nil
        }
        self.anchor = Anchor(frame)
        lastGesture = gesture
        return gesture
    }
}
