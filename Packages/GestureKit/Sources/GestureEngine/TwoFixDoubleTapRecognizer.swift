import Foundation
import GestureCore

struct TwoFixDoubleTapRecognizer: Sendable {
    private static let gesturesByFingerPosition: [TrackpadGesture] = [
        .twoFixIndexDoubleTap,
        .twoFixMiddleDoubleTap,
        .twoFixRingDoubleTap,
    ]

    private struct Formation: Sendable {
        let fingerIDs: [Int]
        let positions: [TouchPoint]

        init(_ frame: PreparedFrame) {
            let ordered = frame.byDiagonalRank
            fingerIDs = ordered.map(\.id)
            positions = ordered.map(\.position)
        }

        func liftedFingerPosition(remaining ids: Set<Int>) -> Int? {
            guard ids.count == 2, ids.isSubset(of: fingerIDs) else {
                return nil
            }
            return fingerIDs.firstIndex { !ids.contains($0) }
        }

        func isNearOriginalPosition(_ position: TouchPoint) -> Bool {
            positions.contains { $0.distance(to: position) < GestureThresholds.stationaryTolerance }
        }
    }

    private enum Phase: Sendable {
        case idle
        case firstTap(Formation, since: TimeInterval)
        case betweenTaps(Formation, tappingPosition: Int, since: TimeInterval)
        case secondTap(Formation, tappingPosition: Int, since: TimeInterval)
    }

    private var phase = Phase.idle

    mutating func step(_ context: RecognitionContext) -> TrackpadGesture? {
        let frame = context.frame
        guard (2...3).contains(frame.count) else {
            phase = .idle
            return nil
        }
        switch phase {
        case .idle:
            if context.fingerCountChanged(from: 2, to: 3), context.hasLandedFinger {
                phase = .firstTap(Formation(frame), since: context.timestamp)
            }
        case .firstTap(let formation, let since):
            guard isWithinTapDuration(since, context) else {
                return nil
            }
            if frame.count == 3 {
                if frame.ids != Set(formation.fingerIDs) {
                    phase = .idle
                }
                return nil
            }
            guard context.hasLiftedFinger, let tapping = formation.liftedFingerPosition(remaining: frame.ids),
                  Self.isFirm(context.previous) else {
                phase = .idle
                return nil
            }
            phase = .betweenTaps(formation, tappingPosition: tapping, since: context.timestamp)
        case .betweenTaps(let formation, let tapping, let since):
            guard isWithinTapDuration(since, context) else {
                return nil
            }
            if frame.count == 2 {
                if formation.liftedFingerPosition(remaining: frame.ids) != tapping {
                    phase = .idle
                }
                return nil
            }
            guard context.hasLandedFinger, frame.fingers.allSatisfy({ formation.isNearOriginalPosition($0.position) }) else {
                phase = .idle
                return nil
            }
            phase = .secondTap(formation, tappingPosition: tapping, since: context.timestamp)
        case .secondTap(let formation, let tapping, let since):
            guard isWithinTapDuration(since, context), frame.count == 2 else {
                return nil
            }
            phase = .idle
            guard context.hasLiftedFinger, formation.liftedFingerPosition(remaining: frame.ids) == tapping,
                  Self.isFirm(context.previous) else {
                return nil
            }
            return Self.gesturesByFingerPosition[tapping]
        }
        return nil
    }

    private mutating func isWithinTapDuration(_ since: TimeInterval, _ context: RecognitionContext) -> Bool {
        guard context.timestamp - since <= context.thresholds.tapDuration else {
            phase = .idle
            return false
        }
        return true
    }

    private static func isFirm(_ frame: PreparedFrame) -> Bool {
        frame.fingers.allSatisfy { $0.peakSize > GestureThresholds.twoFixTapMinimumContactSize }
    }
}
