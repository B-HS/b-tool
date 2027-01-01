import Carbon.HIToolbox
import XCTest
@testable import BTool

@MainActor
final class HotkeyCenterTests: XCTestCase {
    private static let first = Shortcut(keyCode: 0, flags: [.command, .option])
    private static let second = Shortcut(keyCode: 1, flags: [.command, .option])

    private let registrar = FakeHotkeyRegistrar()
    private lazy var center = HotkeyCenter(registrar: registrar)

    func testPressAndReleaseReachTheOwner() {
        var events: [String] = []
        center.assign(Self.first, to: "a", name: "A", onPress: { events.append("press") }, onRelease: { events.append("release") })

        registrar.send(.pressed, Self.first)
        registrar.send(.released, Self.first)

        XCTAssertEqual(events, ["press", "release"])
    }

    func testTheSecondOwnerOfAShortcutIsToldWhoHasIt() {
        center.assign(Self.first, to: "a", name: "소리", onPress: {})
        center.assign(Self.first, to: "b", name: "잠금", onPress: {})

        XCTAssertNil(center.failures["a"])
        XCTAssertEqual(center.failures["b"]?.contains("소리"), true)
        XCTAssertEqual(registrar.registered.count, 1)

        center.assign(Self.second, to: "a", name: "소리", onPress: {})

        XCTAssertTrue(center.failures.isEmpty)
        XCTAssertEqual(Set(registrar.registered.values), [Self.first, Self.second])
    }

    func testAShortcutTakenByAnotherAppIsReported() {
        registrar.statuses[Self.first] = OSStatus(eventHotKeyExistsErr)

        center.assign(Self.first, to: "a", name: "A", onPress: {})

        XCTAssertNotNil(center.failures["a"])
    }

    func testRecordingReleasesEveryShortcutAndTakesThemBack() {
        var changes: [Bool] = []
        center.onRecordingChange = { changes.append($0) }
        center.assign(Self.first, to: "a", name: "A", onPress: {})

        center.setRecording(true)
        XCTAssertTrue(registrar.registered.isEmpty)
        center.setRecording(false)

        XCTAssertEqual(Array(registrar.registered.values), [Self.first])
        XCTAssertEqual(changes, [true, false])
    }

    func testOnlyAlwaysOnShortcutsWorkWhilePaused() {
        center.assign(Self.first, to: "a", name: "A", onPress: {})
        center.isPaused = true
        center.assign(Self.first, to: "emergency", name: "E", isAlwaysOn: true, onPress: {})

        XCTAssertTrue(center.failures.isEmpty)
        XCTAssertEqual(Array(registrar.registered.values), [Self.first])

        center.remove(prefix: "emergency")
        center.isPaused = false

        XCTAssertEqual(Array(registrar.registered.values), [Self.first])
    }

    func testAShortcutNeedsAModifierUnlessItIsAFunctionKey() {
        XCTAssertFalse(Shortcut(keyCode: 0, modifiers: 0).isValid)
        XCTAssertTrue(Shortcut(keyCode: UInt32(kVK_F1), modifiers: 0).isValid)
        XCTAssertEqual(Shortcut(keyCode: UInt32(kVK_LeftArrow), flags: [.control, .option, .command]).displayString, "⌃⌥⌘←")
    }
}
