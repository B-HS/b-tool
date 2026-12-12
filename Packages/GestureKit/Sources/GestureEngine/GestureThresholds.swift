import Foundation
import GestureCore

struct GestureThresholds: Hashable, Sendable {
    struct Swipe: Hashable, Sendable {
        let fingerVerticalTravel: Double
        let totalVerticalTravel: Double
        let fingerHorizontalTravel: Double
        let totalHorizontalTravel: Double
    }

    static let stationaryTolerance = 0.001.squareRoot()
    static let thumbEdgeBand = 0.1
    static let sideThumbMinimumGap = 0.25
    static let palmMinimumAxisDifference = 5.5
    static let bottomThumbMinimumDrop = 0.4

    static let oneFixTapMinimumRestDuration: TimeInterval = 0.06
    static let oneFixTapMaximumFingerDistance = 0.15.squareRoot()
    static let oneFixTapClickSuppressionWindow: TimeInterval = 0.05

    static let oneFixSlideMaximumFingerDistance = 0.2.squareRoot()
    static let oneFixSlideFixedFingerTolerance = 0.0001.squareRoot()
    static let oneFixSlideMinimumTravel = 0.012.squareRoot()
    static let oneFixSlideMaximumAxisCosine = 0.8
    static let oneFixSlideDurationInTapDurations = 2.0
    static let modeToggleMinimumContactSize = 0.1

    static let oneFixTwoSlideThumbGap = 0.35
    static let oneFixTwoSlideFourFingerThumbGap = 0.45
    static let oneFixTwoSlideMeanTravel = 0.018.squareRoot()
    static let oneFixTwoSlideFingerTravel = 0.01.squareRoot()

    static let twoFixTapMinimumContactSize = 0.15
    static let twoFixSlideMaximumRestingDistance = 0.1.squareRoot()
    static let twoFixSlideStopDistance = 0.002
    private static let referenceTwoFixSlideHorizontalTravel = 0.07
    private static let referenceTwoFixSlideVerticalTravel = 0.08

    static let threeFingerSwipe = Swipe(
        fingerVerticalTravel: 0.08,
        totalVerticalTravel: 0.35,
        fingerHorizontalTravel: 0.06,
        totalHorizontalTravel: 0.30
    )
    static let fourFingerSwipe = Swipe(
        fingerVerticalTravel: 0.08,
        totalVerticalTravel: 0.46,
        fingerHorizontalTravel: 0.07,
        totalHorizontalTravel: 0.40
    )

    static let pinchMaximumOuterFingerCosine = 0.1
    static let pinchLeftFingerMinimumTravel = 0.005.squareRoot()
    static let pinchRightFingerMinimumTravel = 0.003.squareRoot()
    private static let pinchSquaredSpreadChangePerIndexRingDistance = 0.455

    static let sequentialTouchMinimumLandingGap: TimeInterval = 0.015
    static let sequentialTouchMaximumMeanDrift = 0.1

    static let sideScrollEdgeBand = 0.08
    static let autoScrollPixelsPerCubedTravel = 400.0
    static let autoScrollDeadZonePixels = 0.1
    static let autoScrollMinimumInterval: TimeInterval = 0.01

    static let drawingMaximumHorizontalSpread = 0.65
    static let twoFingerDrawingMaximumVerticalSpread = 0.6
    static let oneFingerDrawingMaximumVerticalSpread = 0.5
    static let twoFingerDrawingMinimumY = 0.14
    static let drawingPalmMinimumMajorAxis = 11.0
    static let drawingPalmMinimumAngleDifference = Double.pi / 6
    static let drawingSegmentLength = 0.0002.squareRoot()
    static let twoFingerDrawingValidationSegmentCount = 5
    static let twoFingerDrawingValidationFingerTravel = 0.003.squareRoot()
    static let twoFingerDrawingMaximumSquaredSpreadChange = 0.13
    static let drawingHintDelay: TimeInterval = 0.3

    private static let fourFingerTapConfirmationInTapDurations = 0.5
    private static let contactSizePerSensitivity = 0.1

    let tapDuration: TimeInterval
    let minimumNewContactSize: Double
    let indexRingDistance: Double
    let twoFixSlideHorizontalTravel: Double
    let twoFixSlideVerticalTravel: Double
    let pinchSquaredSpreadChange: Double

    init(parameters: RecognitionParameters) {
        let indexRingScale = parameters.indexRingDistance / RecognitionParameters.defaultIndexRingDistance
        tapDuration = parameters.tapDuration
        minimumNewContactSize = parameters.sensitivity * Self.contactSizePerSensitivity
        indexRingDistance = parameters.indexRingDistance
        twoFixSlideHorizontalTravel = Self.referenceTwoFixSlideHorizontalTravel * indexRingScale
        twoFixSlideVerticalTravel = Self.referenceTwoFixSlideVerticalTravel * indexRingScale
        pinchSquaredSpreadChange = Self.pinchSquaredSpreadChangePerIndexRingDistance * parameters.indexRingDistance
    }

    var oneFixSlideDuration: TimeInterval {
        tapDuration * Self.oneFixSlideDurationInTapDurations
    }

    var fourFingerTapConfirmationDelay: TimeInterval {
        tapDuration * Self.fourFingerTapConfirmationInTapDurations
    }
}
