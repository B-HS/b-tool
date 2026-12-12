import Foundation

/// The tracking phase of one contact as reported by the multitouch device.
public enum TouchPhase: String, Hashable, Sendable, Codable, CaseIterable {
    case notTracking
    case startInRange
    case hoverInRange
    case makeTouch
    case touching
    case breakTouch
    case lingerInRange
    case outOfRange

    /// `true` for the phases in which the finger physically touches the surface:
    /// ``makeTouch``, ``touching`` and ``breakTouch``. The finger count of a frame is the number of its
    /// contacts with this property, for the recognizer and the system layer alike.
    public var isInContact: Bool {
        switch self {
        case .makeTouch, .touching, .breakTouch:
            true
        case .notTracking, .startInRange, .hoverInRange, .lingerInRange, .outOfRange:
            false
        }
    }
}

/// One finger (or other contact) in a ``TouchFrame``.
public struct TouchContact: Hashable, Sendable, Codable, Identifiable {
    /// Path identifier assigned by the device. Stable from touch-down to lift-off on one device and may be
    /// reused afterwards. Identity across devices is the pair of ``TouchFrame/deviceID`` and this value.
    public var id: Int
    public var phase: TouchPhase
    public var position: TouchPoint
    public var velocity: TouchVelocity
    /// Device-reported contact size (total capacitance). Unitless; larger means a firmer or wider contact.
    public var size: Double
    /// Orientation of the contact ellipse in radians, as reported by the device.
    public var angle: Double
    /// Major axis of the contact ellipse in device units.
    public var majorAxis: Double
    /// Minor axis of the contact ellipse in device units.
    public var minorAxis: Double

    public init(
        id: Int,
        phase: TouchPhase,
        position: TouchPoint,
        velocity: TouchVelocity = .zero,
        size: Double = 1,
        angle: Double = 0,
        majorAxis: Double = 0,
        minorAxis: Double = 0
    ) {
        self.id = id
        self.phase = phase
        self.position = position
        self.velocity = velocity
        self.size = size
        self.angle = angle
        self.majorAxis = majorAxis
        self.minorAxis = minorAxis
    }
}
