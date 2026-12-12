import Foundation

public enum Handedness: String, Hashable, Sendable, Codable, CaseIterable {
    case right
    case left
}

/// Tunable recognition values shared by all trackpad gestures. Values are clamped to their ranges when
/// created or decoded.
public struct RecognitionParameters: Hashable, Sendable, Codable {
    public static let defaultTapDuration: TimeInterval = 0.25
    public static let tapDurationRange: ClosedRange<TimeInterval> = 0.10...0.40
    public static let defaultSensitivity = 4.6666
    public static let sensitivityRange: ClosedRange<Double> = 4...10
    public static let defaultIndexRingDistance = 0.33
    public static let indexRingDistanceRange: ClosedRange<Double> = 0.10...0.45
    public static let defaults = RecognitionParameters()

    /// Time window for taps and multi-step gestures, in seconds (Jitouch "Tap Speed").
    public var tapDuration: TimeInterval
    /// Higher values require a firmer tap. A newly landing finger needs a contact size above `sensitivity / 10`.
    public var sensitivity: Double
    /// Left-handed mode mirrors the surface horizontally before recognition.
    public var handedness: Handedness
    /// Typical horizontal spread between index and ring finger in normalized surface units. Also scales
    /// the Two-Fix One-Slide and Three-Finger Pinch thresholds by `indexRingDistance / 0.33`.
    public var indexRingDistance: Double

    public init(
        tapDuration: TimeInterval = defaultTapDuration,
        sensitivity: Double = defaultSensitivity,
        handedness: Handedness = .right,
        indexRingDistance: Double = defaultIndexRingDistance
    ) {
        self.tapDuration = tapDuration.clamped(to: Self.tapDurationRange)
        self.sensitivity = sensitivity.clamped(to: Self.sensitivityRange)
        self.handedness = handedness
        self.indexRingDistance = indexRingDistance.clamped(to: Self.indexRingDistanceRange)
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            tapDuration: container.decodeLeniently(TimeInterval.self, forKey: .tapDuration) ?? Self.defaultTapDuration,
            sensitivity: container.decodeLeniently(Double.self, forKey: .sensitivity) ?? Self.defaultSensitivity,
            handedness: container.decodeLeniently(Handedness.self, forKey: .handedness) ?? .right,
            indexRingDistance: container.decodeLeniently(Double.self, forKey: .indexRingDistance)
                ?? Self.defaultIndexRingDistance
        )
    }
}

extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        Swift.min(Swift.max(self, range.lowerBound), range.upperBound)
    }
}
