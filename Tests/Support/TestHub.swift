import AppKit
import LockKit
import SwitcherKit
@testable import BTool

@MainActor
final class FakeHotkeyRegistrar: HotkeyRegistering {
    var onEvent: ((UInt32, HotkeyPhase) -> Void)?
    var statuses: [Shortcut: OSStatus] = [:]
    private(set) var registered: [UInt32: Shortcut] = [:]

    func register(_ shortcut: Shortcut, slot: UInt32) -> OSStatus {
        let status = statuses[shortcut] ?? noErr
        if status == noErr {
            registered[slot] = shortcut
        }
        return status
    }

    func unregister(slot: UInt32) {
        registered[slot] = nil
    }

    func send(_ phase: HotkeyPhase, _ shortcut: Shortcut) {
        for (slot, candidate) in registered where candidate == shortcut {
            onEvent?(slot, phase)
        }
    }
}

@MainActor
final class TestHub {
    private let domain: String
    let directory: URL
    let defaults: UserDefaults
    let registrar = FakeHotkeyRegistrar()
    let gestures: PreviewGestureServices
    let hub: ToolHub

    init(
        gestures: PreviewGestureServices = PreviewGestureServices(),
        hasPassword: Bool = false,
        surface: (any LockSurfacing)? = nil
    ) {
        let name = "com.bhs.btool.tests.\(UUID().uuidString)"
        domain = name
        self.gestures = gestures
        directory = .temporaryDirectory.appending(path: name)
        defaults = UserDefaults(suiteName: name) ?? .standard
        hub = ToolHub(
            preferences: HubPreferences(defaults: defaults),
            launchAtLogin: PreviewLaunchAtLogin(state: .enabled),
            gestureServices: gestures.services,
            hotkeys: HotkeyCenter(registrar: registrar),
            soundStore: SoundSettingsStore(fileURL: directory.appending(path: "sound.json")),
            switcherStore: PreferenceStore(fileURL: directory.appending(path: "switcher.json")),
            cursorSettings: CursorSettings(defaults: defaults),
            usage: UsageTool(isDemo: true, defaults: defaults),
            passwords: InMemoryPasswordStore(initial: hasPassword ? "password" : nil),
            lockStore: UserDefaultsSettingsStore(defaults: defaults),
            lockSurface: surface,
            corners: CornersTool(setting: WindowCornerSetting(application: name as CFString)),
            defaults: defaults
        )
    }

    deinit {
        UserDefaults.standard.removePersistentDomain(forName: domain)
        try? FileManager.default.removeItem(at: directory)
    }
}
