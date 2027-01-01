import LockKit

@MainActor
final class LockHotkeyBridge: @preconcurrency HotkeyManaging {
    private let hotkeys: HotkeyCenter
    private var identifiers: Set<String> = []

    init(hotkeys: HotkeyCenter) {
        self.hotkeys = hotkeys
    }

    func register(_ combo: HotkeyCombo, id: String, action: @escaping () -> Void) throws {
        guard combo.hasAnyModifier else {
            throw HotkeyError.noModifier
        }
        guard !identifiers.contains(id) else {
            throw HotkeyError.alreadyRegistered(id: id)
        }
        hotkeys.assign(
            Shortcut(keyCode: combo.keyCode, modifiers: combo.modifiers),
            to: id,
            name: id,
            isAlwaysOn: true,
            onPress: action
        )
        guard hotkeys.failures[id] == nil else {
            hotkeys.remove(prefix: id)
            throw HotkeyError.registrationFailed(-1)
        }
        identifiers.insert(id)
    }

    func unregister(id: String) {
        if identifiers.remove(id) != nil {
            hotkeys.remove(prefix: id)
        }
    }

    func unregisterAll() {
        identifiers.forEach(hotkeys.remove)
        identifiers = []
    }

    func isRegistered(id: String) -> Bool {
        identifiers.contains(id)
    }
}
