import XCTest
@testable import LockKit

final class SettingsTests: XCTestCase {

    private func freshSuite() -> UserDefaults {
        let name = "screenlock.tests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        return d
    }

    func test_defaultsWhenEmpty() {
        let s = UserDefaultsSettingsStore(defaults: freshSuite())
        let loaded = s.load()
        XCTAssertEqual(loaded.lockHotkey, HotkeyCombo.defaultLock)
        XCTAssertNil(loaded.unlockHotkey)
    }

    func test_saveAndLoadLockHotkey() {
        let s = UserDefaultsSettingsStore(defaults: freshSuite())
        var settings = s.load()
        let new = HotkeyCombo(keyCode: 100, modifiers: 0xFF)
        settings.lockHotkey = new
        s.save(settings)
        XCTAssertEqual(s.load().lockHotkey, new)
    }

    func test_saveAndLoadUnlockHotkey() {
        let s = UserDefaultsSettingsStore(defaults: freshSuite())
        var settings = s.load()
        let new = HotkeyCombo(keyCode: 50, modifiers: 0x100)
        settings.unlockHotkey = new
        s.save(settings)
        XCTAssertEqual(s.load().unlockHotkey, new)
    }

    func test_clearingUnlockHotkey() {
        let s = UserDefaultsSettingsStore(defaults: freshSuite())
        var settings = s.load()
        settings.unlockHotkey = HotkeyCombo(keyCode: 1, modifiers: 0x100)
        s.save(settings)
        XCTAssertNotNil(s.load().unlockHotkey)
        settings.unlockHotkey = nil
        s.save(settings)
        XCTAssertNil(s.load().unlockHotkey)
    }

    func test_inMemoryStore() {
        let s = InMemorySettingsStore()
        XCTAssertEqual(s.load().lockHotkey, HotkeyCombo.defaultLock)
        var new = AppSettings()
        new.lockHotkey = HotkeyCombo(keyCode: 7, modifiers: 0x100)
        s.save(new)
        XCTAssertEqual(s.load().lockHotkey, new.lockHotkey)
    }
}
