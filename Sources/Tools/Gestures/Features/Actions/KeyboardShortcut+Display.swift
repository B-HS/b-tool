import AppKit
import GestureCore

extension KeyboardShortcut {
    private static let namedKeys: [UInt16: String] = [
        36: "↩", 48: "⇥", 51: "⌫", 53: "⎋", 71: "⌧", 76: "⌤", 117: "⌦",
        115: "↖", 119: "↘", 116: "⇞", 121: "⇟",
        123: "←", 124: "→", 125: "↓", 126: "↑",
        122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9",
        109: "F10", 103: "F11", 111: "F12", 105: "F13", 107: "F14", 113: "F15", 106: "F16", 64: "F17",
        79: "F18", 80: "F19", 90: "F20",
    ]
    private static let spaceKeyCode: UInt16 = 49
    private static let keysReportingFunctionFlag: Set<UInt16> = [
        114, 115, 116, 117, 119, 121, 123, 124, 125, 126,
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, 105, 107, 113, 106, 64, 79, 80, 90,
    ]

    init(recordedKeyCode keyCode: UInt16, characters: String?, modifierFlags: NSEvent.ModifierFlags) {
        let label = characters?.trimmingCharacters(in: .whitespacesAndNewlines.union(.controlCharacters)).uppercased()
        let hasOwnName = Self.namedKeys[keyCode] != nil || keyCode == Self.spaceKeyCode
        self.init(
            keyCode: keyCode,
            modifiers: KeyModifiers(
                modifierFlags: modifierFlags,
                ignoresFunction: Self.keysReportingFunctionFlag.contains(keyCode)
            ),
            keyLabel: hasOwnName || label?.isEmpty != false ? nil : label
        )
    }

    var displayString: String {
        modifiers.displaySymbols + keyName
    }

    private var keyName: String {
        if keyCode == Self.spaceKeyCode {
            return String(localized: "스페이스")
        }
        return Self.namedKeys[keyCode] ?? keyLabel ?? String(localized: "키 \(Int(keyCode))")
    }
}

extension KeyModifiers {
    init(modifierFlags: NSEvent.ModifierFlags, ignoresFunction: Bool) {
        let pairs: [(NSEvent.ModifierFlags, KeyModifiers)] = [
            (.shift, .shift), (.control, .control), (.option, .option), (.command, .command),
        ]
        var modifiers = pairs.reduce(into: KeyModifiers()) { result, pair in
            if modifierFlags.contains(pair.0) {
                result.insert(pair.1)
            }
        }
        if modifierFlags.contains(.function), !ignoresFunction {
            modifiers.insert(.function)
        }
        self = modifiers
    }

    var displaySymbols: String {
        let symbols: [(KeyModifiers, String)] = [
            (.function, "fn"), (.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘"),
        ]
        return symbols.filter { contains($0.0) }.map(\.1).joined()
    }
}
