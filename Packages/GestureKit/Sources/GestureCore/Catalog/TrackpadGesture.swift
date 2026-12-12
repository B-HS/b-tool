import Foundation

/// Groups trackpad gestures the way the settings screen lists them.
public enum TrackpadGestureFamily: String, Hashable, Sendable, Codable, CaseIterable {
    case oneFix
    case twoFix
    case threeFinger
    case fourFinger
    case sequentialTouch
    case sideScroll
}

/// Every trackpad gesture FourGesture recognizes. Raw values are persisted and must not change.
public enum TrackpadGesture: String, Hashable, Sendable, Codable, CodingKeyRepresentable, CaseIterable {
    case oneFixLeftTap
    case oneFixRightTap
    case oneFixOneSlide
    case oneFixTwoSlideUp
    case oneFixTwoSlideDown
    case oneFixPressTwoSlideUp
    case oneFixPressTwoSlideDown
    case twoFixIndexDoubleTap
    case twoFixMiddleDoubleTap
    case twoFixRingDoubleTap
    case twoFixOneSlideUp
    case twoFixOneSlideDown
    case twoFixOneSlideLeft
    case twoFixOneSlideRight
    case threeFingerTap
    case threeFingerClick
    case threeFingerPinchIn
    case threeFingerPinchOut
    case threeSwipeUp
    case threeSwipeDown
    case threeSwipeLeft
    case threeSwipeRight
    case fourFingerTap
    case fourFingerClick
    case fourSwipeUp
    case fourSwipeDown
    case fourSwipeLeft
    case fourSwipeRight
    case pinkyToIndex
    case indexToPinky
    case leftSideScroll
    case rightSideScroll

    public var family: TrackpadGestureFamily {
        switch self {
        case .oneFixLeftTap, .oneFixRightTap, .oneFixOneSlide, .oneFixTwoSlideUp, .oneFixTwoSlideDown,
             .oneFixPressTwoSlideUp, .oneFixPressTwoSlideDown:
            .oneFix
        case .twoFixIndexDoubleTap, .twoFixMiddleDoubleTap, .twoFixRingDoubleTap, .twoFixOneSlideUp,
             .twoFixOneSlideDown, .twoFixOneSlideLeft, .twoFixOneSlideRight:
            .twoFix
        case .threeFingerTap, .threeFingerClick, .threeFingerPinchIn, .threeFingerPinchOut, .threeSwipeUp,
             .threeSwipeDown, .threeSwipeLeft, .threeSwipeRight:
            .threeFinger
        case .fourFingerTap, .fourFingerClick, .fourSwipeUp, .fourSwipeDown, .fourSwipeLeft, .fourSwipeRight:
            .fourFinger
        case .pinkyToIndex, .indexToPinky:
            .sequentialTouch
        case .leftSideScroll, .rightSideScroll:
            .sideScroll
        }
    }

    /// Number of fingers on the surface while the gesture is performed.
    public var fingerCount: Int {
        switch self {
        case .oneFixLeftTap, .oneFixRightTap, .oneFixOneSlide, .leftSideScroll, .rightSideScroll:
            2
        case .oneFixTwoSlideUp, .oneFixTwoSlideDown, .oneFixPressTwoSlideUp, .oneFixPressTwoSlideDown,
             .twoFixIndexDoubleTap, .twoFixMiddleDoubleTap, .twoFixRingDoubleTap, .twoFixOneSlideUp,
             .twoFixOneSlideDown, .twoFixOneSlideLeft, .twoFixOneSlideRight, .threeFingerTap, .threeFingerClick,
             .threeFingerPinchIn, .threeFingerPinchOut, .threeSwipeUp, .threeSwipeDown, .threeSwipeLeft,
             .threeSwipeRight:
            3
        case .fourFingerTap, .fourFingerClick, .fourSwipeUp, .fourSwipeDown, .fourSwipeLeft, .fourSwipeRight,
             .pinkyToIndex, .indexToPinky:
            4
        }
    }

    public var kind: GestureKind {
        switch self {
        case .oneFixOneSlide, .leftSideScroll, .rightSideScroll:
            .continuous
        case .threeFingerClick, .fourFingerClick:
            .physicalClick
        default:
            .discrete
        }
    }

    /// The only action this gesture accepts besides ``GestureAction/none``, or `nil` when it accepts any
    /// non-mode action.
    public var requiredAction: BuiltInAction? {
        switch self {
        case .oneFixOneSlide:
            .moveResize
        case .leftSideScroll, .rightSideScroll:
            .autoScroll
        default:
            nil
        }
    }

    /// `true` when the gesture is performed while the trackpad is physically pressed, so the system layer
    /// must release the pressed button after running the action.
    public var holdsPhysicalPress: Bool {
        self == .oneFixPressTwoSlideUp || self == .oneFixPressTwoSlideDown
    }
}
