import Foundation
import GestureCore

struct TwoFingerDrawingStart: Sendable {
    enum Outcome: Sendable {
        case pending
        case validated(path: [TouchPoint])
        case abandoned
    }

    private let starts: [Int: TouchPoint]
    private let startSquaredSpread: Double
    private var path: [TouchPoint]

    init?(_ context: RecognitionContext) {
        let fingers = context.frame.unfilteredFingers
        guard context.previous.unfilteredFingers.count < 2, fingers.count == 2, !context.isButtonPressed,
              !Self.isPalm(fingers) else {
            return nil
        }
        let points = fingers.map(context.surfacePosition(of:))
        let spread = points[1] - points[0]
        guard abs(spread.dx) > context.thresholds.indexRingDistance,
              abs(spread.dx) < GestureThresholds.drawingMaximumHorizontalSpread,
              abs(spread.dy) < GestureThresholds.twoFingerDrawingMaximumVerticalSpread,
              points.allSatisfy({ $0.y > GestureThresholds.twoFingerDrawingMinimumY }) else {
            return nil
        }
        starts = Dictionary(uniqueKeysWithValues: zip(fingers.map(\.id), points))
        startSquaredSpread = spread.squaredLength
        path = [TouchPoint.mean(of: points)]
    }

    mutating func step(_ context: RecognitionContext) -> Outcome {
        let fingers = context.frame.unfilteredFingers
        let origins = fingers.compactMap { starts[$0.id] }
        guard fingers.count == 2, origins.count == 2 else {
            return .abandoned
        }
        let points = fingers.map(context.surfacePosition(of:))
        let midpoint = TouchPoint.mean(of: points)
        guard midpoint.distance(to: path[path.count - 1]) > GestureThresholds.drawingSegmentLength else {
            return .pending
        }
        path.append(midpoint)
        guard path.count > GestureThresholds.twoFingerDrawingValidationSegmentCount else {
            return .pending
        }
        let isEachFingerDrawing = zip(points, origins).allSatisfy {
            $0.distance(to: $1) >= GestureThresholds.twoFingerDrawingValidationFingerTravel
        }
        let spreadChange = abs((points[1] - points[0]).squaredLength - startSquaredSpread)
        guard isEachFingerDrawing, spreadChange < GestureThresholds.twoFingerDrawingMaximumSquaredSpreadChange else {
            return .abandoned
        }
        return .validated(path: path)
    }

    private static func isPalm(_ fingers: [TrackedFinger]) -> Bool {
        guard fingers.allSatisfy({ $0.majorAxis >= GestureThresholds.drawingPalmMinimumMajorAxis }) else {
            return false
        }
        let difference = abs(fingers[0].angle - fingers[1].angle).truncatingRemainder(dividingBy: .pi)
        return min(difference, .pi - difference) >= GestureThresholds.drawingPalmMinimumAngleDifference
    }
}

struct OneFingerDrawingStart: Sendable {
    enum Outcome: Sendable {
        case pending
        case started(at: TouchPoint)
        case abandoned
    }

    private let starts: [Int: TouchPoint]
    private let secondFingerID: Int
    private let secondLandingTime: TimeInterval
    private var secondPeakSize: Double

    init?(_ context: RecognitionContext) {
        let fingers = context.frame.unfilteredFingers
        let previous = context.previous.unfilteredFingers
        guard previous.count == 1, fingers.count == 2, !context.isButtonPressed,
              let resting = fingers.first(where: { $0.id == previous[0].id }),
              let second = fingers.first(where: { $0.id != resting.id }) else {
            return nil
        }
        let restingPoint = context.surfacePosition(of: resting)
        let secondPoint = context.surfacePosition(of: second)
        let spread = secondPoint - restingPoint
        guard abs(spread.dx) > context.thresholds.indexRingDistance,
              abs(spread.dx) < GestureThresholds.drawingMaximumHorizontalSpread,
              abs(spread.dy) < GestureThresholds.oneFingerDrawingMaximumVerticalSpread else {
            return nil
        }
        starts = [resting.id: restingPoint, second.id: secondPoint]
        secondFingerID = second.id
        secondLandingTime = second.landingTime
        secondPeakSize = second.peakSize
    }

    mutating func step(_ context: RecognitionContext) -> Outcome {
        let fingers = context.frame.unfilteredFingers
        guard context.timestamp - secondLandingTime <= context.thresholds.tapDuration,
              fingers.allSatisfy({ starts[$0.id] != nil }) else {
            return .abandoned
        }
        switch fingers.count {
        case 2:
            let isStill = fingers.allSatisfy { finger in
                starts[finger.id].map {
                    context.surfacePosition(of: finger).distance(to: $0) < GestureThresholds.stationaryTolerance
                } ?? false
            }
            guard isStill else {
                return .abandoned
            }
            if let second = fingers.first(where: { $0.id == secondFingerID }) {
                secondPeakSize = second.peakSize
            }
            return .pending
        case 1 where secondPeakSize > context.thresholds.minimumNewContactSize:
            return .started(at: context.surfacePosition(of: fingers[0]))
        default:
            return .abandoned
        }
    }
}
