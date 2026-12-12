import CoreGraphics
import XCTest
@testable import FourGesture

final class CharacterKeyMapTests: XCTestCase {
    private enum KeyCode {
        static let ansiW: CGKeyCode = 0x0D
        static let ansiQ: CGKeyCode = 0x0C
        static let dvorakW: CGKeyCode = 0x2B
        static let azertyW: CGKeyCode = 0x06
    }

    func testCurrentLayoutDecidesWhichKeyTypesACharacter() {
        let dvorak = CharacterKeyMap(layoutKeyCodes: ["w": KeyCode.dvorakW])
        let azerty = CharacterKeyMap(layoutKeyCodes: ["w": KeyCode.azertyW, "q": KeyCode.ansiW])

        XCTAssertEqual(dvorak.keyCode(for: "w"), KeyCode.dvorakW)
        XCTAssertEqual(azerty.keyCode(for: "w"), KeyCode.azertyW)
        XCTAssertEqual(azerty.keyCode(for: "q"), KeyCode.ansiW)
    }

    func testCharactersMissingFromTheLayoutFallBackToANSIPositions() {
        let empty = CharacterKeyMap(layoutKeyCodes: [:])

        XCTAssertEqual(empty.keyCode(for: "w"), KeyCode.ansiW)
        XCTAssertEqual(empty.keyCode(for: "q"), KeyCode.ansiQ)
        XCTAssertNil(empty.keyCode(for: "1"))
    }
}
