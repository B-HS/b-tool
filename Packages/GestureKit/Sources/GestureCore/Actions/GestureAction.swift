import Foundation

/// Modifier keys of a ``KeyboardShortcut``. Raw values are persisted.
public struct KeyModifiers: OptionSet, Hashable, Sendable, Codable {
    public static let shift = KeyModifiers(rawValue: 1 << 0)
    public static let control = KeyModifiers(rawValue: 1 << 1)
    public static let option = KeyModifiers(rawValue: 1 << 2)
    public static let command = KeyModifiers(rawValue: 1 << 3)
    public static let function = KeyModifiers(rawValue: 1 << 4)

    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }
}

/// A user-recorded key combination that is posted as key-down and key-up events.
public struct KeyboardShortcut: Hashable, Sendable, Codable {
    /// macOS virtual key code (`kVK_*`).
    public var keyCode: UInt16
    public var modifiers: KeyModifiers
    /// Text shown for the key in the UI, captured when the shortcut was recorded.
    public var keyLabel: String?

    public init(keyCode: UInt16, modifiers: KeyModifiers, keyLabel: String? = nil) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = keyLabel
    }
}

/// An application referenced by bundle identifier. `displayName` is kept for apps that are not installed.
public struct ApplicationIdentity: Hashable, Sendable, Codable {
    public var bundleIdentifier: String
    public var displayName: String

    public init(bundleIdentifier: String, displayName: String) {
        self.bundleIdentifier = bundleIdentifier
        self.displayName = displayName
    }
}

/// What a gesture does. Persisted with synthesized `Codable`; case names and labels must not change.
public enum GestureAction: Hashable, Sendable, Codable {
    /// Explicitly does nothing. In an application entry it hides the global binding.
    case none
    case builtIn(BuiltInAction)
    case keyboardShortcut(KeyboardShortcut)
    case launchApplication(ApplicationIdentity)
    /// Opens a file or folder with its default application. `.scpt` and `.scptd` files run with `osascript`;
    /// FourGesture has no Apple Events entitlement, so a script that controls other applications may be
    /// refused by the system and is reported as an action failure.
    case openFile(path: String)
    /// Opens a URL in the default browser. The UI normalizes the string (trims, adds `http://`) before saving.
    case openURL(String)

    /// Whether this action may be bound to `gesture`. Mode gestures accept only their mode action or
    /// ``none``; every other gesture rejects mode actions.
    public func isAllowed(for gesture: GestureID) -> Bool {
        if case .trackpad(let trackpadGesture) = gesture, let requiredAction = trackpadGesture.requiredAction {
            return self == .none || self == .builtIn(requiredAction)
        }
        if case .builtIn(let action) = self {
            return !action.isModeAction
        }
        return true
    }
}
