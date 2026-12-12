import AppKit
import GestureCore
import XCTest
@testable import FourGesture

final class KeyboardShortcutDisplayTests: XCTestCase {
    private static let kKeyCode: UInt16 = 40
    private static let oneKeyCode: UInt16 = 18
    private static let returnKeyCode: UInt16 = 36
    private static let leftArrowKeyCode: UInt16 = 123
    private static let f5KeyCode: UInt16 = 96
    private static let unknownKeyCode: UInt16 = 200

    func testModifierSymbolsFollowTheSystemOrder() {
        let shortcut = KeyboardShortcut(
            keyCode: Self.kKeyCode,
            modifiers: [.command, .shift, .option, .control, .function],
            keyLabel: "K"
        )

        XCTAssertEqual(shortcut.displayString, "fn⌃⌥⇧⌘K")
    }

    func testNamedKeysUseSymbolsWhateverTheStoredLabel() {
        XCTAssertEqual(KeyboardShortcut(keyCode: Self.returnKeyCode, modifiers: .command, keyLabel: "X").displayString, "⌘↩")
        XCTAssertEqual(KeyboardShortcut(keyCode: Self.leftArrowKeyCode, modifiers: .option).displayString, "⌥←")
        XCTAssertEqual(KeyboardShortcut(keyCode: Self.f5KeyCode, modifiers: []).displayString, "F5")
    }

    func testMissingLabelFallsBackToTheKeyCode() {
        let shortcut = KeyboardShortcut(keyCode: Self.unknownKeyCode, modifiers: .control)

        XCTAssertTrue(shortcut.displayString.hasPrefix("⌃"))
        XCTAssertTrue(shortcut.displayString.hasSuffix("200"))
    }

    func testRecordingUppercasesTheUnmodifiedCharacter() {
        let shortcut = KeyboardShortcut(recordedKeyCode: Self.kKeyCode, characters: "k", modifierFlags: [.command, .shift])

        XCTAssertEqual(shortcut, KeyboardShortcut(keyCode: Self.kKeyCode, modifiers: [.command, .shift], keyLabel: "K"))
        XCTAssertEqual(shortcut.displayString, "⇧⌘K")
    }

    func testRecordingKeepsTheBaseKeyOfAShiftedDigit() {
        let shortcut = KeyboardShortcut(recordedKeyCode: Self.oneKeyCode, characters: "1", modifierFlags: [.shift, .control])

        XCTAssertEqual(shortcut.displayString, "⌃⇧1")
    }

    func testRecordingIgnoresTheFunctionFlagThatArrowAndFunctionKeysAlwaysCarry() {
        let arrow = KeyboardShortcut(
            recordedKeyCode: Self.leftArrowKeyCode,
            characters: "\u{F702}",
            modifierFlags: [.function, .numericPad, .command]
        )
        let letter = KeyboardShortcut(recordedKeyCode: Self.kKeyCode, characters: "k", modifierFlags: [.function])

        XCTAssertEqual(arrow.modifiers, .command)
        XCTAssertNil(arrow.keyLabel)
        XCTAssertEqual(letter.modifiers, .function)
    }

    @MainActor
    func testLabelsComeFromTheASCIICapableLayoutWhateverTheInputSource() throws {
        let characters = try XCTUnwrap(ASCIIKeyboardLayout.characters(forKeyCode: Self.kKeyCode))

        XCTAssertEqual(characters.count, 1)
        XCTAssertTrue(characters.allSatisfy { $0.isASCII && $0.isLetter })
    }

    func testRecordingDropsControlCharacterLabels() {
        let shortcut = KeyboardShortcut(recordedKeyCode: Self.unknownKeyCode, characters: "\u{10}", modifierFlags: [])

        XCTAssertNil(shortcut.keyLabel)
    }
}
