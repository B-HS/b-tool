import Foundation
import GestureCore

struct RecognitionContext: Sendable {
    let frame: PreparedFrame
    let previous: PreparedFrame
    let thresholds: GestureThresholds
    let handedness: Handedness
    let isButtonPressed: Bool
    let characterRecognition: CharacterRecognitionSettings

    var timestamp: TimeInterval {
        frame.timestamp
    }

    var hasLandedFinger: Bool {
        frame.fingers.contains { finger in !previous.unfilteredFingers.contains { $0.id == finger.id } }
    }

    var hasLiftedFinger: Bool {
        previous.fingers.contains { finger in !frame.unfilteredFingers.contains { $0.id == finger.id } }
    }

    func fingerCountChanged(from previousCount: Int, to count: Int) -> Bool {
        previous.count == previousCount && frame.count == count
    }

    func fingerCountRose(to count: Int) -> Bool {
        previous.count < count && frame.count == count
    }

    func surfacePosition(of finger: TrackedFinger) -> TouchPoint {
        finger.position.mirrored(for: handedness)
    }

    func physicalTravel(_ travel: SurfaceVector) -> SurfaceVector {
        SurfaceVector(dx: handedness == .left ? -travel.dx : travel.dx, dy: travel.dy)
    }
}

struct GestureFamilies: Sendable {
    var oneFixTap = OneFixTapRecognizer()
    var oneFixSlide = OneFixSlideDetector()
    var oneFixTwoSlide = OneFixTwoSlideRecognizer()
    var twoFixDoubleTap = TwoFixDoubleTapRecognizer()
    var twoFixOneSlide = TwoFixOneSlideRecognizer()
    var threeFingerTap = MultiFingerTapRecognizer(fingerCount: 3)
    var fourFingerTap = MultiFingerTapRecognizer(fingerCount: 4)
    var threeFingerSwipe = MultiFingerSwipeRecognizer(
        up: .threeSwipeUp,
        down: .threeSwipeDown,
        left: .threeSwipeLeft,
        right: .threeSwipeRight,
        thresholds: GestureThresholds.threeFingerSwipe
    )
    var fourFingerSwipe = MultiFingerSwipeRecognizer(
        up: .fourSwipeUp,
        down: .fourSwipeDown,
        left: .fourSwipeLeft,
        right: .fourSwipeRight,
        thresholds: GestureThresholds.fourFingerSwipe
    )
    var threeFingerPinch = ThreeFingerPinchRecognizer()
    var sequentialTouch = SequentialTouchRecognizer()
}
