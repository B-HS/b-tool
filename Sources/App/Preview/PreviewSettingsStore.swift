import GestureCore

@MainActor
final class PreviewSettingsStore: SettingsPersisting {
    private(set) var storedSettings: GestureSettings
    private(set) var loadCount = 0
    private(set) var savedSettings: [GestureSettings] = []
    private(set) var flushCount = 0

    init(settings: GestureSettings) {
        storedSettings = settings
    }

    func load() -> GestureSettings {
        loadCount += 1
        return storedSettings
    }

    func save(_ settings: GestureSettings) {
        savedSettings.append(settings)
        storedSettings = settings
    }

    func flush() {
        flushCount += 1
    }
}
