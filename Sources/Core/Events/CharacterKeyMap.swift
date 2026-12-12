import Carbon
import CoreGraphics

struct CharacterKeyMap {
    private static let maximumKeyCode: CGKeyCode = 128
    private static let commandModifierState = UInt32((cmdKey >> 8) & 0xFF)
    private static let ansiKeyCodes: [Character: CGKeyCode] = [
        "a": 0x00, "s": 0x01, "d": 0x02, "f": 0x03, "h": 0x04, "g": 0x05, "z": 0x06, "x": 0x07, "c": 0x08,
        "v": 0x09, "b": 0x0B, "q": 0x0C, "w": 0x0D, "e": 0x0E, "r": 0x0F, "y": 0x10, "t": 0x11, "o": 0x1F,
        "u": 0x20, "i": 0x22, "p": 0x23, "l": 0x25, "j": 0x26, "k": 0x28, "n": 0x2D, "m": 0x2E,
    ]

    let layoutKeyCodes: [Character: CGKeyCode]

    func keyCode(for character: Character) -> CGKeyCode? {
        layoutKeyCodes[character] ?? Self.ansiKeyCodes[character]
    }

    @MainActor
    static func current() -> CharacterKeyMap {
        guard let inputSource = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue(),
              let layoutPointer = TISGetInputSourceProperty(inputSource, kTISPropertyUnicodeKeyLayoutData)
        else {
            return CharacterKeyMap(layoutKeyCodes: [:])
        }
        let layoutData = Unmanaged<CFData>.fromOpaque(layoutPointer).takeUnretainedValue() as Data
        return CharacterKeyMap(layoutKeyCodes: layoutData.withUnsafeBytes { buffer in
            buffer.baseAddress.map { keyCodes(in: $0.assumingMemoryBound(to: UCKeyboardLayout.self)) } ?? [:]
        })
    }

    private static func keyCodes(in layout: UnsafePointer<UCKeyboardLayout>) -> [Character: CGKeyCode] {
        var keyCodes: [Character: CGKeyCode] = [:]
        for keyCode in 0..<maximumKeyCode {
            var deadKeyState: UInt32 = 0
            var length = 0
            var characters = [UniChar](repeating: 0, count: 4)
            let status = UCKeyTranslate(
                layout,
                keyCode,
                UInt16(kUCKeyActionDisplay),
                commandModifierState,
                UInt32(LMGetKbdType()),
                OptionBits(kUCKeyTranslateNoDeadKeysBit),
                &deadKeyState,
                characters.count,
                &length,
                &characters
            )
            guard status == noErr, length == 1, let scalar = Unicode.Scalar(characters[0]) else {
                continue
            }
            let character = Character(scalar)
            if keyCodes[character] == nil {
                keyCodes[character] = keyCode
            }
        }
        return keyCodes
    }
}
