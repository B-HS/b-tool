import Foundation
import GestureCore

struct TwoFixOneSlideRecognizer: Sendable {
    private struct Slide: Sendable {
        let slidingID: Int
        let restingStarts: [Int: TouchPoint]
        var anchor: TouchPoint
        var lastPosition: TouchPoint
        var isMoving = false
    }

    private var slide: Slide?

    mutating func step(_ context: RecognitionContext) -> TrackpadGesture? {
        guard var slide else {
            slide = Self.start(context)
            return nil
        }
        self.slide = nil
        let frame = context.frame
        let isRestingStill = slide.restingStarts.allSatisfy { id, start in
            frame.finger(id).map { $0.position.distance(to: start) < GestureThresholds.stationaryTolerance } ?? false
        }
        guard isRestingStill else {
            return nil
        }
        guard let sliding = frame.finger(slide.slidingID) else {
            guard frame.count == 2, slide.isMoving else {
                return nil
            }
            return Self.direction(from: slide.anchor, to: slide.lastPosition, context)
        }
        guard frame.count == 3 else {
            return nil
        }
        let frameTravel = sliding.position.distance(to: slide.lastPosition)
        slide.lastPosition = sliding.position
        slide.isMoving = slide.isMoving
            || sliding.position.distance(to: slide.anchor) >= GestureThresholds.stationaryTolerance
        var gesture: TrackpadGesture?
        if slide.isMoving, frameTravel < GestureThresholds.twoFixSlideStopDistance,
           let recognized = Self.direction(from: slide.anchor, to: sliding.position, context) {
            gesture = recognized
            slide.anchor = sliding.position
            slide.isMoving = false
        }
        self.slide = slide
        return gesture
    }

    private static func start(_ context: RecognitionContext) -> Slide? {
        let previous = context.previous.fingers
        guard context.fingerCountChanged(from: 2, to: 3),
              previous.allSatisfy({ context.frame.finger($0.id) != nil }),
              previous[0].position.distance(to: previous[1].position) < GestureThresholds.twoFixSlideMaximumRestingDistance,
              let sliding = context.frame.byDiagonalRank.first else {
            return nil
        }
        let resting = context.frame.fingers.filter { $0.id != sliding.id }
        return Slide(
            slidingID: sliding.id,
            restingStarts: Dictionary(uniqueKeysWithValues: resting.map { ($0.id, $0.position) }),
            anchor: sliding.position,
            lastPosition: sliding.position
        )
    }

    private static func direction(from anchor: TouchPoint, to position: TouchPoint, _ context: RecognitionContext) -> TrackpadGesture? {
        let travel = context.physicalTravel(position - anchor)
        let thresholds = context.thresholds
        guard abs(travel.dx) >= thresholds.twoFixSlideHorizontalTravel
                || abs(travel.dy) >= thresholds.twoFixSlideVerticalTravel else {
            return nil
        }
        if abs(travel.dx) > abs(travel.dy) {
            return travel.dx > 0 ? .twoFixOneSlideRight : .twoFixOneSlideLeft
        }
        return travel.dy > 0 ? .twoFixOneSlideUp : .twoFixOneSlideDown
    }
}
