import XCTest
@testable import BTool

final class WindowCornerSettingTests: XCTestCase {
    private let domain = "com.bhs.btool.tests.corners.\(UUID().uuidString)" as CFString

    override func tearDown() {
        _ = WindowCornerSetting(application: domain, isSupported: true).restoreDefault()
        UserDefaults.standard.removePersistentDomain(forName: domain as String)
    }

    func testBothKeysAreWrittenAndRemovedTogether() {
        let setting = WindowCornerSetting(application: domain, isSupported: true)
        XCTAssertEqual(setting.read(), .systemDefault)

        XCTAssertTrue(setting.apply(radius: 0))
        XCTAssertEqual(WindowCornerSetting.keys.map(value), [0.01, 0.01])
        XCTAssertEqual(setting.read(), .uniform(WindowCornerSetting.squareRadius))

        XCTAssertTrue(setting.restoreDefault())
        XCTAssertEqual(WindowCornerSetting.keys.map(value), [nil, nil])
        XCTAssertEqual(setting.read(), .systemDefault)
    }

    func testOneKeyOrDifferentValuesArePartial() {
        let setting = WindowCornerSetting(application: domain, isSupported: true)
        write(16, to: WindowCornerSetting.keys[0])
        XCTAssertEqual(setting.read(), .partial)
        write(20, to: WindowCornerSetting.keys[1])
        XCTAssertEqual(setting.read(), .partial)
        write(16, to: WindowCornerSetting.keys[1])
        XCTAssertEqual(setting.read(), .uniform(16))
    }

    func testNothingIsWrittenBeforeTheSupportedVersion() {
        let setting = WindowCornerSetting(application: domain, isSupported: false)
        XCTAssertFalse(setting.apply(radius: 10))
        XCTAssertEqual(WindowCornerSetting.keys.map(value), [nil, nil])
        write(16, to: WindowCornerSetting.keys[0])
        XCTAssertFalse(setting.restoreDefault())
        XCTAssertEqual(value(WindowCornerSetting.keys[0]), 16)
    }

    private func value(_ key: String) -> Double? {
        let value = CFPreferencesCopyValue(key as CFString, domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        return (value as? NSNumber)?.doubleValue
    }

    private func write(_ value: Double, to key: String) {
        CFPreferencesSetValue(key as CFString, NSNumber(value: value), domain, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }
}
