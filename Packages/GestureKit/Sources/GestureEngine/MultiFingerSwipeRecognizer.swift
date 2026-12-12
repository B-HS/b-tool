import Foundation
import GestureCore

struct MultiFingerSwipeRecognizer: Sendable {
    private let up: TrackpadGesture
    private let down: TrackpadGesture
    private let left: TrackpadGesture
    private let right: TrackpadGesture
    private let thresholds: GestureThresholds.Swipe
    private var starts: [Int: TouchPoint] = [:]
    private var lastGesture: TrackpadGesture?

    init(
        up: TrackpadGesture,
        down: TrackpadGesture,
        left: TrackpadGesture,
        right: TrackpadGesture,
        thresholds: GestureThresholds.Swipe
    ) {
        self.up = up
        self.down = down
        self.left = left
        self.right = right
        self.thresholds = thresholds
    }

    mutating func step(_ context: RecognitionContext) -> TrackpadGesture? {
        let frame = context.frame
        guard frame.count == up.fingerCount else {
            starts = [:]
            lastGesture = nil
            return nil
        }
        guard Set(starts.keys) == frame.ids else {
            starts = Self.positions(of: frame)
            lastGesture = nil
            return nil
        }
        let travels = frame.fingers.compactMap { finger in
            starts[finger.id].map { context.physicalTravel(finger.position - $0) }
        }
        guard let gesture = gesture(for: travels), gesture != lastGesture else {
            return nil
        }
        starts = Self.positions(of: frame)
        lastGesture = gesture
        return gesture
    }

    private func gesture(for travels: [SurfaceVector]) -> TrackpadGesture? {
        let vertical = Self.signedProgress(
            travels.map(\.dy),
            fingerTravel: thresholds.fingerVerticalTravel,
            totalTravel: thresholds.totalVerticalTravel
        )
        let horizontal = Self.signedProgress(
            travels.map(\.dx),
            fingerTravel: thresholds.fingerHorizontalTravel,
            totalTravel: thresholds.totalHorizontalTravel
        )
        if let vertical, abs(vertical) >= abs(horizontal ?? 0) {
            return vertical > 0 ? up : down
        }
        guard let horizontal else {
            return nil
        }
        return horizontal > 0 ? right : left
    }

    private static func signedProgress(_ components: [Double], fingerTravel: Double, totalTravel: Double) -> Double? {
        let total = components.reduce(0, +)
        guard components.allSatisfy({ abs($0) >= fingerTravel }), abs(total) > totalTravel else {
            return nil
        }
        return total / totalTravel
    }

    private static func positions(of frame: PreparedFrame) -> [Int: TouchPoint] {
        Dictionary(uniqueKeysWithValues: frame.fingers.map { ($0.id, $0.position) })
    }
}
