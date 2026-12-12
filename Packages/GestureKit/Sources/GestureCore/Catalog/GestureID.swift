import Foundation

/// How a gesture is delivered by the recognizer.
public enum GestureKind: String, Hashable, Sendable, Codable {
    /// Fires once per recognition as ``GestureEvent/discrete(_:)``. Some fire again within the same touch.
    case discrete
    /// Drives a mode with began, changed and ended events instead of a one-shot action.
    case continuous
    /// Recognized when the trackpad is physically clicked with N fingers; reported through ``ClickAssessment``.
    case physicalClick
}

/// Which application's bindings apply to a gesture.
public enum GestureApplicationScope: String, Hashable, Sendable, Codable {
    /// The application that owns the UI element under the mouse cursor.
    case underCursor
    /// The frontmost application.
    case frontmost
}

/// Identifies any gesture: a trackpad gesture or a drawn character.
public enum GestureID: Hashable, Sendable {
    case trackpad(TrackpadGesture)
    case character(CharacterGesture)

    public var kind: GestureKind {
        switch self {
        case .trackpad(let gesture):
            gesture.kind
        case .character:
            .discrete
        }
    }

    public var applicationScope: GestureApplicationScope {
        switch self {
        case .trackpad:
            .underCursor
        case .character:
            .frontmost
        }
    }
}

extension GestureID: RawRepresentable {
    private static let trackpadPrefix = "trackpad."
    private static let characterPrefix = "character."

    public init?(rawValue: String) {
        if rawValue.hasPrefix(Self.trackpadPrefix),
           let gesture = TrackpadGesture(rawValue: String(rawValue.dropFirst(Self.trackpadPrefix.count))) {
            self = .trackpad(gesture)
            return
        }
        if rawValue.hasPrefix(Self.characterPrefix),
           let gesture = CharacterGesture(rawValue: String(rawValue.dropFirst(Self.characterPrefix.count))) {
            self = .character(gesture)
            return
        }
        return nil
    }

    public var rawValue: String {
        switch self {
        case .trackpad(let gesture):
            Self.trackpadPrefix + gesture.rawValue
        case .character(let gesture):
            Self.characterPrefix + gesture.rawValue
        }
    }
}

extension GestureID: CaseIterable {
    public static var allCases: [GestureID] {
        TrackpadGesture.allCases.map(GestureID.trackpad) + CharacterGesture.allCases.map(GestureID.character)
    }
}

extension GestureID: Codable {
    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let rawValue = try container.decode(String.self)
        guard let gesture = GestureID(rawValue: rawValue) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unknown gesture identifier \(rawValue)"
            )
        }
        self = gesture
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
