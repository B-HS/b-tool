import GestureCore
import LockKit
import XCTest
@testable import BTool

@MainActor
final class ToolHubTests: XCTestCase {
    private final class FakeSurface: LockSurfacing {
        var callbacks: LockSurfaceCallbacks?

        func present(callbacks: LockSurfaceCallbacks) { self.callbacks = callbacks }
        func dismiss() { callbacks = nil }
        func showError(_ error: LockSurfaceError) {}
        func setEmergencyHintVisible(_ visible: Bool) {}
    }

    private static let emergency = Shortcut(keyCode: 32, flags: [.control, .option, .shift, .command])

    func testLockingStopsGesturesAndEveryShortcutButTheEmergencyOne() throws {
        let surface = FakeSurface()
        let test = TestHub(hasPassword: true, surface: surface)
        let hub = test.hub
        hub.setEnabled(true, for: .gestures)
        hub.setEnabled(true, for: .arrange)
        hub.setEnabled(true, for: .cursor)
        hub.setEnabled(true, for: .lock)
        let shortcuts = Set(test.registrar.registered.values)
        XCTAssertTrue(shortcuts.contains(hub.lock.shortcut))
        hub.lock.setEmergencyShortcut(Self.emergency)

        XCTAssertTrue(hub.lock.lock())

        XCTAssertTrue(hub.lock.isLocked)
        XCTAssertEqual(Array(test.registrar.registered.values), [Self.emergency])
        XCTAssertEqual(test.gestures.runtime.appliedSettings.last?.isEnabled, false)
        XCTAssertTrue(hub.switcher.isSuspended)

        try XCTUnwrap(surface.callbacks).onSubmitPassword("wrong")
        XCTAssertTrue(hub.lock.isLocked)
        try XCTUnwrap(surface.callbacks).onSubmitPassword("password")

        XCTAssertFalse(hub.lock.isLocked)
        XCTAssertEqual(Set(test.registrar.registered.values), shortcuts)
        XCTAssertEqual(test.gestures.runtime.appliedSettings.last?.isEnabled, true)
        XCTAssertFalse(hub.switcher.isSuspended)
    }

    func testThereIsNoEmergencyUnlockUntilOneIsChosen() throws {
        let test = TestHub(hasPassword: true, surface: FakeSurface())
        test.hub.setEnabled(true, for: .lock)
        XCTAssertNil(test.hub.lock.emergencyShortcut)

        XCTAssertTrue(test.hub.lock.lock())
        XCTAssertTrue(test.registrar.registered.isEmpty)
        test.hub.setEnabled(false, for: .lock)

        test.hub.lock.setEmergencyShortcut(Self.emergency)
        let reopened = UserDefaultsSettingsStore(defaults: test.defaults).load()
        XCTAssertEqual(reopened.unlockHotkey?.keyCode, Self.emergency.keyCode)
        test.hub.lock.setEmergencyShortcut(test.hub.lock.shortcut)
        XCTAssertNotNil(test.hub.lock.emergencyShortcutFailure)
        test.hub.lock.setEmergencyShortcut(nil)
        XCTAssertNil(UserDefaultsSettingsStore(defaults: test.defaults).load().unlockHotkey)
    }

    func testTheLockShortcutWithoutAPasswordOpensTheLockSettings() {
        let test = TestHub()
        var didOpen = false
        test.hub.onOpenSettings = { didOpen = true }
        test.hub.setEnabled(true, for: .lock)

        test.registrar.send(.pressed, test.hub.lock.shortcut)

        XCTAssertTrue(didOpen)
        XCTAssertEqual(test.hub.route, .tool(.lock))
        XCTAssertEqual(test.hub.lock.failure, .noPassword)
    }

    func testTurningAToolOffReleasesItsShortcutsAndIsRemembered() {
        let test = TestHub()
        test.hub.setEnabled(true, for: .arrange)
        XCTAssertFalse(test.registrar.registered.isEmpty)

        test.hub.setEnabled(false, for: .arrange)

        XCTAssertTrue(test.registrar.registered.isEmpty)
        XCTAssertFalse(HubPreferences(defaults: test.defaults).isEnabled(.arrange))
        XCTAssertTrue(HubPreferences(defaults: test.defaults).isEnabled(.sound))
        XCTAssertFalse(HubPreferences(defaults: test.defaults).isEnabled(.usage))
    }

    func testDefaultShortcutsOfAllToolsDoNotCollide() {
        let test = TestHub(hasPassword: true)
        for tool in [Tool.arrange, .cursor, .lock] {
            test.hub.setEnabled(true, for: tool)
        }
        XCTAssertTrue(test.hub.hotkeys.failures.isEmpty)
    }
}
