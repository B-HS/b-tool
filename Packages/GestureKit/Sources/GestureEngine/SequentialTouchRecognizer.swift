import Foundation
import GestureCore

struct SequentialTouchRecognizer: Sendable {
    private struct Sequence: Sendable {
        let landings: [TrackedFinger]
        let lastLandingTime: TimeInterval
        var restingPositions: [Int: TouchPoint] = [:]

        var isComplete: Bool {
            landings.count == TrackpadGesture.indexToPinky.fingerCount
        }
    }

    private var sequence: Sequence?

    static func gesture(forLandingOrder fingers: [TrackedFinger]) -> TrackpadGesture? {
        let ordered = fingers.sorted { $0.landingTime < $1.landingTime }
        guard ordered.count >= 2, Set(ordered.map(\.landingTime)).count == ordered.count else {
            return nil
        }
        var meanRank = ordered[0].landingPosition.diagonalRank
        var gesture: TrackpadGesture?
        for (index, finger) in ordered.enumerated().dropFirst() {
            let rank = finger.landingPosition.diagonalRank
            let direction: TrackpadGesture = rank > meanRank ? .indexToPinky : .pinkyToIndex
            guard rank != meanRank, gesture == nil || gesture == direction else {
                return nil
            }
            gesture = direction
            meanRank += (rank - meanRank) / Double(index + 1)
        }
        return gesture
    }

    mutating func step(_ context: RecognitionContext) -> TrackpadGesture? {
        guard let current = sequence else {
            if context.fingerCountChanged(from: 0, to: 1) {
                sequence = Sequence(landings: context.frame.fingers, lastLandingTime: context.timestamp)
            }
            return nil
        }
        sequence = nil
        guard context.timestamp - current.lastLandingTime <= context.thresholds.tapDuration else {
            return nil
        }
        guard current.isComplete else {
            extend(current, context)
            return nil
        }
        return release(current, context)
    }

    private mutating func extend(_ current: Sequence, _ context: RecognitionContext) {
        let frame = context.frame
        let landedIDs = Set(current.landings.map(\.id))
        guard landedIDs.isSubset(of: frame.ids) else {
            return
        }
        let newFingers = frame.fingers.filter { !landedIDs.contains($0.id) }
        guard let newFinger = newFingers.first else {
            sequence = current
            return
        }
        let landings = current.landings + [newFinger]
        guard newFingers.count == 1,
              newFinger.landingTime - current.lastLandingTime >= GestureThresholds.sequentialTouchMinimumLandingGap,
              Self.gesture(forLandingOrder: landings) != nil else {
            return
        }
        var extended = Sequence(landings: landings, lastLandingTime: newFinger.landingTime)
        if extended.isComplete {
            extended.restingPositions = Dictionary(uniqueKeysWithValues: frame.fingers.map { ($0.id, $0.position) })
        }
        sequence = extended
    }

    private mutating func release(_ current: Sequence, _ context: RecognitionContext) -> TrackpadGesture? {
        let fingers = context.frame.fingers
        let restingPositions = fingers.compactMap { current.restingPositions[$0.id] }
        guard restingPositions.count == fingers.count else {
            return nil
        }
        guard !fingers.isEmpty else {
            return Self.gesture(forLandingOrder: current.landings)
        }
        let drift = TouchPoint.mean(of: fingers.map(\.position)) - TouchPoint.mean(of: restingPositions)
        if drift.length < GestureThresholds.sequentialTouchMaximumMeanDrift {
            sequence = current
        }
        return nil
    }
}
