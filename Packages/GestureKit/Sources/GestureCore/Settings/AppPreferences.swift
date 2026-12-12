import Foundation

public enum LogLevel: String, Hashable, Sendable, Codable, CaseIterable {
    case quiet
    case standard
    case info
    case debug
}

/// Keys posted by ``BuiltInAction/scrollToTop`` and ``BuiltInAction/scrollToBottom``.
public enum ScrollToEdgeMethod: String, Hashable, Sendable, Codable, CaseIterable {
    /// Home and End.
    case homeEnd
    /// Command-Up and Command-Down.
    case commandArrow
}

/// Options that change how built-in actions are performed.
public struct ActionOptions: Hashable, Sendable, Codable {
    public static let defaults = ActionOptions()

    public var scrollToEdgeMethod: ScrollToEdgeMethod

    public init(scrollToEdgeMethod: ScrollToEdgeMethod = .homeEnd) {
        self.scrollToEdgeMethod = scrollToEdgeMethod
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        scrollToEdgeMethod = container.decodeLeniently(ScrollToEdgeMethod.self, forKey: .scrollToEdgeMethod)
            ?? Self.defaults.scrollToEdgeMethod
    }
}

/// Application-level preferences that are not about recognition.
public struct AppPreferences: Hashable, Sendable, Codable {
    public static let defaults = AppPreferences()

    public var showsMenuBarIcon: Bool
    public var logLevel: LogLevel
    /// Mirror of the login item state. The system login item registration is the source of truth.
    public var launchAtLogin: Bool

    public init(showsMenuBarIcon: Bool = true, logLevel: LogLevel = .standard, launchAtLogin: Bool = false) {
        self.showsMenuBarIcon = showsMenuBarIcon
        self.logLevel = logLevel
        self.launchAtLogin = launchAtLogin
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = Self.defaults
        showsMenuBarIcon = container.decodeLeniently(Bool.self, forKey: .showsMenuBarIcon) ?? defaults.showsMenuBarIcon
        logLevel = container.decodeLeniently(LogLevel.self, forKey: .logLevel) ?? defaults.logLevel
        launchAtLogin = container.decodeLeniently(Bool.self, forKey: .launchAtLogin) ?? defaults.launchAtLogin
    }
}
