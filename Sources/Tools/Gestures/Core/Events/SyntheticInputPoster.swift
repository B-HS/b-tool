import AppKit
import CoreGraphics
import GestureCore
import OSLog

@MainActor
final class SyntheticInputPoster: SyntheticInputPosting {
    private struct ModifierKey {
        let modifier: KeyModifiers
        let keyCode: CGKeyCode
        let flag: CGEventFlags
    }

    nonisolated static let eventUserData: Int64 = 0x4647_5354
    private static let postingTap = CGEventTapLocation.cghidEventTap
    private static let modifierKeys = [
        ModifierKey(modifier: .control, keyCode: 0x3B, flag: .maskControl),
        ModifierKey(modifier: .option, keyCode: 0x3A, flag: .maskAlternate),
        ModifierKey(modifier: .shift, keyCode: 0x38, flag: .maskShift),
        ModifierKey(modifier: .command, keyCode: 0x37, flag: .maskCommand),
    ]
    private static let mediaKeySubtype: Int16 = 8
    private static let mediaKeyTypeShift = 16
    private static let mediaKeyStateShift = 8
    private static let mediaKeyDownState = 0xA
    private static let mediaKeyUpState = 0xB
    private static let scrollWheelCount: UInt32 = 1

    private let source = CGEventSource(stateID: .privateState)

    init() {
        source?.userData = Self.eventUserData
    }

    nonisolated static func isPosted(_ event: CGEvent) -> Bool {
        event.getIntegerValueField(.eventSourceUserData) == eventUserData
    }

    func postKeys(_ combination: KeyCombination) {
        guard let keyCode = keyCode(for: combination.key) else {
            Logger.coreActions.coreLog(.error, "no key code for a synthesized shortcut")
            return
        }
        let pressedModifierKeys = Self.modifierKeys.filter { combination.modifiers.contains($0.modifier) }
        var flags: CGEventFlags = combination.modifiers.contains(.function) ? .maskSecondaryFn : []
        for modifierKey in pressedModifierKeys {
            flags.insert(modifierKey.flag)
            postKey(modifierKey.keyCode, isDown: true, flags: flags)
        }
        postKey(keyCode, isDown: true, flags: flags)
        postKey(keyCode, isDown: false, flags: flags)
        for modifierKey in pressedModifierKeys.reversed() {
            flags.remove(modifierKey.flag)
            postKey(modifierKey.keyCode, isDown: false, flags: flags)
        }
    }

    func postMediaKey(_ mediaKey: MediaKey) {
        for state in [Self.mediaKeyDownState, Self.mediaKeyUpState] {
            let stateBits = state << Self.mediaKeyStateShift
            let event = NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(stateBits)),
                timestamp: 0,
                windowNumber: 0,
                context: nil,
                subtype: Self.mediaKeySubtype,
                data1: mediaKey.rawValue << Self.mediaKeyTypeShift | stateBits,
                data2: -1
            )?.cgEvent
            event?.setIntegerValueField(.eventSourceUserData, value: Self.eventUserData)
            event?.post(tap: Self.postingTap)
        }
    }

    func postClick(_ click: ClickConversion) {
        let location = ScreenCoordinates.cursorLocation
        let flags: CGEventFlags = click == .commandLeft ? .maskCommand : []
        for transition in [ButtonTransition.down, .up] {
            postMouse(click.button.eventType(for: transition), button: click.button, at: location, flags: flags)
        }
    }

    func postLeftButtonRelease() {
        postMouse(.leftMouseUp, button: .left, at: ScreenCoordinates.cursorLocation, flags: [])
    }

    func postScroll(verticalPixels: Int32) {
        let event = CGEvent(
            scrollWheelEvent2Source: source,
            units: .pixel,
            wheelCount: Self.scrollWheelCount,
            wheel1: verticalPixels,
            wheel2: 0,
            wheel3: 0
        )
        event?.post(tap: Self.postingTap)
    }

    func moveCursor(to location: CGPoint) {
        postMouse(.mouseMoved, button: .left, at: location, flags: [])
    }

    private func keyCode(for key: KeyCombination.Key) -> CGKeyCode? {
        switch key {
        case .virtualKey(let keyCode):
            keyCode
        case .character(let character):
            CharacterKeyMap.current().keyCode(for: character)
        }
    }

    private func postKey(_ keyCode: CGKeyCode, isDown: Bool, flags: CGEventFlags) {
        let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: isDown)
        event?.flags = flags
        event?.post(tap: Self.postingTap)
    }

    private func postMouse(_ type: CGEventType, button: MouseButton, at location: CGPoint, flags: CGEventFlags) {
        let event = CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: location, mouseButton: button.cgButton)
        event?.flags = flags
        event?.post(tap: Self.postingTap)
    }
}
