import Foundation

public struct AppSettings: Equatable {
    public var lockHotkey: HotkeyCombo
    public var unlockHotkey: HotkeyCombo?

    public init(lockHotkey: HotkeyCombo = .defaultLock, unlockHotkey: HotkeyCombo? = nil) {
        self.lockHotkey = lockHotkey
        self.unlockHotkey = unlockHotkey
    }
}

public protocol SettingsStoring {
    func load() -> AppSettings
    func save(_ settings: AppSettings)
}

public final class UserDefaultsSettingsStore: SettingsStoring {
    private let defaults: UserDefaults
    private let lockKey = "screenlock.lockHotkey"
    private let unlockKey = "screenlock.unlockHotkey"

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    public func load() -> AppSettings {
        var settings = AppSettings()
        if let data = defaults.data(forKey: lockKey),
           let combo = try? JSONDecoder().decode(HotkeyCombo.self, from: data) {
            settings.lockHotkey = combo
        }
        if let data = defaults.data(forKey: unlockKey),
           let combo = try? JSONDecoder().decode(HotkeyCombo.self, from: data) {
            settings.unlockHotkey = combo
        }
        return settings
    }

    public func save(_ settings: AppSettings) {
        if let data = try? JSONEncoder().encode(settings.lockHotkey) {
            defaults.set(data, forKey: lockKey)
        }
        if let combo = settings.unlockHotkey,
           let data = try? JSONEncoder().encode(combo) {
            defaults.set(data, forKey: unlockKey)
        } else {
            defaults.removeObject(forKey: unlockKey)
        }
    }
}

public final class InMemorySettingsStore: SettingsStoring {
    public var current: AppSettings

    public init(initial: AppSettings = AppSettings()) {
        self.current = initial
    }

    public func load() -> AppSettings { current }
    public func save(_ settings: AppSettings) { current = settings }
}
