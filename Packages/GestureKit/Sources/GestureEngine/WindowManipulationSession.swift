import Foundation
import GestureCore

struct WindowManipulationSession: Sendable {
    struct Step: Sendable {
        var events: [GestureEvent] = []
        var isFinished = false
    }

    private struct ToggleTap: Sendable {
        let starts: [Int: TouchPoint]
        let startTime: TimeInterval
    }

    private var mode: WindowManipulationMode
    private(set) var hasBegun = false
    private var endSlide = OneFixSlideDetector()
    private var endTap: TrackedFinger?
    private var toggleTap: ToggleTap?
    private var isToggleBlocked = false

    init(mode: WindowManipulationMode) {
        self.mode = mode
    }

    mutating func step(_ context: RecognitionContext) -> Step {
        var step = Step()
        if !hasBegun {
            step.isFinished = context.frame.count == 0
            guard context.frame.count == 1 else {
                return step
            }
            hasBegun = true
            step.events.append(.windowManipulation(.began(mode)))
        }
        let isEndedBySlide = endSlide.step(context) != nil
        let isEndedByTap = stepEndTap(context)
        if isEndedBySlide || isEndedByTap {
            step.events.append(.windowManipulation(.ended))
            step.isFinished = true
            return step
        }
        if stepToggleTap(context) {
            mode = mode == .move ? .resize : .move
            step.events.append(.windowManipulation(.modeChanged(mode)))
        }
        return step
    }

    private mutating func stepEndTap(_ context: RecognitionContext) -> Bool {
        let frame = context.frame
        if context.fingerCountChanged(from: 0, to: 1) {
            endTap = frame.fingers[0]
            return false
        }
        guard let tap = endTap else {
            return false
        }
        if frame.count == 1, let finger = frame.finger(tap.id),
           finger.position.distance(to: tap.landingPosition) < GestureThresholds.stationaryTolerance {
            return false
        }
        endTap = nil
        return frame.count == 0 && context.timestamp - tap.landingTime <= context.thresholds.tapDuration
    }

    private mutating func stepToggleTap(_ context: RecognitionContext) -> Bool {
        let frame = context.frame
        if frame.count <= 1 {
            isToggleBlocked = false
        }
        guard !isToggleBlocked else {
            return false
        }
        guard let tap = toggleTap else {
            if context.fingerCountRose(to: 2), context.hasLandedFinger {
                toggleTap = ToggleTap(
                    starts: Dictionary(uniqueKeysWithValues: frame.fingers.map { ($0.id, $0.position) }),
                    startTime: context.timestamp
                )
            }
            return false
        }
        let isWithinTime = context.timestamp - tap.startTime <= context.thresholds.tapDuration
        let isStationary = frame.fingers.allSatisfy { finger in
            tap.starts[finger.id].map { finger.position.distance(to: $0) < GestureThresholds.stationaryTolerance } ?? false
        }
        if frame.count == 2, isWithinTime, isStationary {
            return false
        }
        toggleTap = nil
        let isFirm = context.previous.fingers.allSatisfy { $0.peakSize >= GestureThresholds.modeToggleMinimumContactSize }
        guard frame.count < 2, context.hasLiftedFinger, isWithinTime, isStationary, isFirm else {
            isToggleBlocked = frame.count > 1
            return false
        }
        return true
    }
}
