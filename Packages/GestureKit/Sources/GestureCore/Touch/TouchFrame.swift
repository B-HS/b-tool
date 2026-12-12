import Foundation

/// Identifies one multitouch device for the lifetime of its connection.
public struct TouchDeviceID: RawRepresentable, Hashable, Sendable, Codable {
    public let rawValue: UInt64

    public init(rawValue: UInt64) {
        self.rawValue = rawValue
    }
}

/// Physical size of a device's sensing area.
public struct TouchSurface: Hashable, Sendable, Codable {
    public var widthMillimeters: Double
    public var heightMillimeters: Double

    public init(widthMillimeters: Double, heightMillimeters: Double) {
        self.widthMillimeters = widthMillimeters
        self.heightMillimeters = heightMillimeters
    }
}

/// All contacts reported by one device at one instant.
///
/// The device delivers frames continuously while at least one contact exists and sends exactly one
/// frame with no contacts after the last contact ends.
public struct TouchFrame: Hashable, Sendable, Codable {
    public var deviceID: TouchDeviceID
    /// Seconds on the clock of `ProcessInfo.processInfo.systemUptime`. Every timestamp given to one
    /// recognizer (frames, clicks, scrolls and ``GestureRecognizer/advance(to:)``) uses this clock.
    /// Recognizers only compare timestamps and never read a clock.
    public var timestamp: TimeInterval
    /// Frame counter reported by the device.
    public var sequenceNumber: Int
    /// Physical size of the device, or `nil` when the device did not report it.
    public var surface: TouchSurface?
    /// Contacts in device order. Holds every contact the device reported, including those that are not
    /// ``TouchPhase/isInContact``; in particular ``TouchPhase/breakTouch`` contacts are never filtered out.
    public var contacts: [TouchContact]

    public init(
        deviceID: TouchDeviceID,
        timestamp: TimeInterval,
        sequenceNumber: Int,
        surface: TouchSurface?,
        contacts: [TouchContact]
    ) {
        self.deviceID = deviceID
        self.timestamp = timestamp
        self.sequenceNumber = sequenceNumber
        self.surface = surface
        self.contacts = contacts
    }
}
