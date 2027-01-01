import Carbon.HIToolbox
import LockKit

extension HotkeyCombo {
    static let emergencyUnlock = HotkeyCombo(
        keyCode: UInt32(kVK_ANSI_U),
        modifiers: UInt32(cmdKey) | UInt32(controlKey) | UInt32(optionKey) | UInt32(shiftKey)
    )
}
