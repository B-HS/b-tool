import GestureCore

struct IndexRingDistanceCalibration: Equatable {
    enum Step: Equatable {
        case indexAndMiddle
        case indexAndRing
        case finished
    }

    private struct Touch: Equatable {
        let deviceID: TouchDeviceID
        var spreadTotal = 0.0
        var spreadFrameCount = 0
        var hadExtraFingers = false
    }

    static let touchesPerStep = 10
    private static let measuredFingerCount = 2

    private(set) var indexAndMiddleSpreads: [Double] = []
    private(set) var indexAndRingSpreads: [Double] = []
    private var touch: Touch?

    var step: Step {
        if indexAndMiddleSpreads.count < Self.touchesPerStep {
            return .indexAndMiddle
        }
        return indexAndRingSpreads.count < Self.touchesPerStep ? .indexAndRing : .finished
    }

    var completedTouchesInStep: Int {
        switch step {
        case .indexAndMiddle:
            indexAndMiddleSpreads.count
        case .indexAndRing:
            indexAndRingSpreads.count
        case .finished:
            Self.touchesPerStep
        }
    }

    var measuredDistance: Double? {
        guard step == .finished, let nearest = indexAndMiddleSpreads.max(), let farthest = indexAndRingSpreads.min() else {
            return nil
        }
        let range = RecognitionParameters.indexRingDistanceRange
        return min(max((nearest + farthest) / 2, range.lowerBound), range.upperBound)
    }

    mutating func record(_ frame: TouchFrame) {
        guard step != .finished else {
            return
        }
        let positions = frame.contacts.filter(\.phase.isInContact).map(\.position)
        guard var current = touch ?? (positions.isEmpty ? nil : Touch(deviceID: frame.deviceID)),
              current.deviceID == frame.deviceID else {
            return
        }
        switch positions.count {
        case 0:
            touch = nil
            finish(current)
            return
        case Self.measuredFingerCount:
            current.spreadTotal += abs(positions[0].x - positions[1].x)
            current.spreadFrameCount += 1
        case let count where count > Self.measuredFingerCount:
            current.hadExtraFingers = true
        default:
            break
        }
        touch = current
    }

    private mutating func finish(_ touch: Touch) {
        guard !touch.hadExtraFingers, touch.spreadFrameCount > 0 else {
            return
        }
        let spread = touch.spreadTotal / Double(touch.spreadFrameCount)
        if step == .indexAndMiddle {
            indexAndMiddleSpreads.append(spread)
        } else {
            indexAndRingSpreads.append(spread)
        }
    }
}
