import AppKit
import Observation

@MainActor
protocol FocusedWindowArranging: AnyObject {
    func arrangeFocusedWindow(_ placement: WindowPlacement?) -> Bool
}

extension AccessibilityWindowController: FocusedWindowArranging {}

@MainActor
@Observable
final class ArrangeTool {
    private static let hotkeyPrefix = "arrange."
    private static let defaultsKey = "arrange.shortcuts"
    private static let similarApps = ["com.knollsoft.Rectangle", "com.knollsoft.Hookshot", "com.crowdcafe.windowmagnet"]

    private let hotkeys: HotkeyCenter
    private let windows: any FocusedWindowArranging
    private let defaults: UserDefaults
    private var changes: [String: Shortcut?]
    private(set) var isRunning = false

    init(
        hotkeys: HotkeyCenter,
        windows: any FocusedWindowArranging = AccessibilityWindowController(),
        defaults: UserDefaults = .standard
    ) {
        self.hotkeys = hotkeys
        self.windows = windows
        self.defaults = defaults
        changes = defaults.data(forKey: Self.defaultsKey)
            .flatMap { try? JSONDecoder().decode([String: Shortcut?].self, from: $0) } ?? [:]
    }

    var hasChanges: Bool {
        !changes.isEmpty
    }

    var similarRunningApp: String? {
        Self.similarApps.lazy
            .compactMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0).first?.localizedName }
            .first
    }

    func start() {
        isRunning = true
        applyHotkeys()
    }

    func stop() {
        isRunning = false
        hotkeys.remove(prefix: Self.hotkeyPrefix)
    }

    func shortcut(for arrangement: WindowArrangement) -> Shortcut? {
        changes[arrangement.rawValue] ?? arrangement.defaultShortcut
    }

    func setShortcut(_ shortcut: Shortcut?, for arrangement: WindowArrangement) {
        if shortcut == arrangement.defaultShortcut {
            changes.removeValue(forKey: arrangement.rawValue)
        } else {
            changes.updateValue(shortcut, forKey: arrangement.rawValue)
        }
        save()
    }

    func restoreDefaultShortcuts() {
        changes = [:]
        save()
    }

    func failure(for arrangement: WindowArrangement) -> String? {
        hotkeys.failures[Self.hotkeyPrefix + arrangement.rawValue]
    }

    private func save() {
        defaults.set(try? JSONEncoder().encode(changes), forKey: Self.defaultsKey)
        applyHotkeys()
    }

    private func applyHotkeys() {
        guard isRunning else {
            return
        }
        hotkeys.update {
            for arrangement in WindowArrangement.allCases {
                hotkeys.assign(
                    shortcut(for: arrangement),
                    to: Self.hotkeyPrefix + arrangement.rawValue,
                    name: String(localized: arrangement.title),
                    onPress: { [weak self] in
                        if self?.windows.arrangeFocusedWindow(arrangement.placement) == false {
                            NSSound.beep()
                        }
                    }
                )
            }
        }
    }
}
