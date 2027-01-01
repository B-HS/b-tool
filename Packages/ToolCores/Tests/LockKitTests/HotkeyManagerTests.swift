import XCTest
import Carbon.HIToolbox
@testable import LockKit

final class HotkeyManagerTests: XCTestCase {

    func test_comboCodableRoundTrip() throws {
        let c = HotkeyCombo.emergencyUnlock
        let data = try JSONEncoder().encode(c)
        let decoded = try JSONDecoder().decode(HotkeyCombo.self, from: data)
        XCTAssertEqual(c, decoded)
    }

    func test_emergencyComboHasAllModifiers() {
        let c = HotkeyCombo.emergencyUnlock
        XCTAssertTrue(c.hasCommand)
        XCTAssertTrue(c.hasControl)
        XCTAssertTrue(c.hasOption)
        XCTAssertTrue(c.hasShift)
        XCTAssertEqual(c.keyCode, UInt32(kVK_ANSI_U))
    }

    func test_defaultLockComboModifiers() {
        let c = HotkeyCombo.defaultLock
        XCTAssertTrue(c.hasCommand)
        XCTAssertTrue(c.hasControl)
        XCTAssertTrue(c.hasOption)
        XCTAssertFalse(c.hasShift)
        XCTAssertEqual(c.keyCode, UInt32(kVK_ANSI_L))
    }

    func test_comboDisplayString() {
        let c = HotkeyCombo.emergencyUnlock
        XCTAssertEqual(c.displayString, "⌃⌥⇧⌘U")
    }

    func test_comboNoModifierThrows() {
        let combo = HotkeyCombo(keyCode: UInt32(kVK_ANSI_A), modifiers: 0)
        XCTAssertFalse(combo.hasAnyModifier)
        let mgr = MockHotkeyManager()
        XCTAssertThrowsError(try mgr.register(combo, id: "x", action: {})) { err in
            XCTAssertEqual(err as? HotkeyError, .noModifier)
        }
    }

    func test_mockRegisterAndFire() throws {
        let mgr = MockHotkeyManager()
        var fired = 0
        try mgr.register(.emergencyUnlock, id: "e") { fired += 1 }
        XCTAssertTrue(mgr.isRegistered(id: "e"))
        mgr.fire(id: "e")
        XCTAssertEqual(fired, 1)
    }

    func test_mockDuplicateRegistrationThrows() throws {
        let mgr = MockHotkeyManager()
        try mgr.register(.emergencyUnlock, id: "e") {}
        XCTAssertThrowsError(try mgr.register(.emergencyUnlock, id: "e") {}) { err in
            XCTAssertEqual(err as? HotkeyError, .alreadyRegistered(id: "e"))
        }
    }

    func test_mockUnregister() throws {
        let mgr = MockHotkeyManager()
        try mgr.register(.emergencyUnlock, id: "e") {}
        mgr.unregister(id: "e")
        XCTAssertFalse(mgr.isRegistered(id: "e"))
        XCTAssertEqual(mgr.unregisterCount, 1)
    }

    func test_mockUnregisterUnknownIsNoop() {
        let mgr = MockHotkeyManager()
        mgr.unregister(id: "ghost")
        XCTAssertEqual(mgr.unregisterCount, 0)
    }

    func test_mockUnregisterAll() throws {
        let mgr = MockHotkeyManager()
        try mgr.register(.emergencyUnlock, id: "a") {}
        try mgr.register(.defaultLock, id: "b") {}
        mgr.unregisterAll()
        XCTAssertFalse(mgr.isRegistered(id: "a"))
        XCTAssertFalse(mgr.isRegistered(id: "b"))
    }

    func test_mockFailureMode() {
        let mgr = MockHotkeyManager()
        mgr.shouldFail = true
        XCTAssertThrowsError(try mgr.register(.emergencyUnlock, id: "e") {}) { err in
            if case .registrationFailed = err as? HotkeyError {} else { XCTFail("wrong error") }
        }
        XCTAssertFalse(mgr.isRegistered(id: "e"))
    }

    func test_realRegistrationAndUnregistration() throws {
        let mgr = CarbonHotkeyManager()
        let combo = HotkeyCombo(
            keyCode: UInt32(kVK_F19),
            modifiers: UInt32(cmdKey) | UInt32(controlKey) | UInt32(optionKey) | UInt32(shiftKey)
        )
        defer { mgr.unregisterAll() }
        try mgr.register(combo, id: "test.f19") {}
        XCTAssertTrue(mgr.isRegistered(id: "test.f19"))
        XCTAssertThrowsError(try mgr.register(combo, id: "test.f19") {}) { err in
            XCTAssertEqual(err as? HotkeyError, .alreadyRegistered(id: "test.f19"))
        }
        mgr.unregister(id: "test.f19")
        XCTAssertFalse(mgr.isRegistered(id: "test.f19"))
    }

    func test_realManagerRejectsNoModifier() {
        let mgr = CarbonHotkeyManager()
        defer { mgr.unregisterAll() }
        let combo = HotkeyCombo(keyCode: UInt32(kVK_ANSI_A), modifiers: 0)
        XCTAssertThrowsError(try mgr.register(combo, id: "bad", action: {})) { err in
            XCTAssertEqual(err as? HotkeyError, .noModifier)
        }
    }
}
