import XCTest
@testable import FourGesture

final class AppBundleTests: XCTestCase {
    private static let forbiddenVersionDigit = "4"

    func testBundleMatchesProjectDefaults() throws {
        let info = try XCTUnwrap(Bundle.main.infoDictionary)
        XCTAssertEqual(Bundle.main.bundleIdentifier, "com.bhs.fourgesture")
        XCTAssertEqual(info["LSUIElement"] as? Bool, true)
        XCTAssertEqual(info["LSMinimumSystemVersion"] as? String, "26.0")
        let version = try XCTUnwrap(info["CFBundleShortVersionString"] as? String)
        let build = try XCTUnwrap(info["CFBundleVersion"] as? String)
        XCTAssertFalse(version.contains(Self.forbiddenVersionDigit))
        XCTAssertFalse(build.contains(Self.forbiddenVersionDigit))
    }

    func testLaunchAtLoginStateTreatsPendingApprovalAsOn() {
        XCTAssertTrue(LaunchAtLoginState.enabled.isOn)
        XCTAssertTrue(LaunchAtLoginState.requiresApproval.isOn)
        XCTAssertFalse(LaunchAtLoginState.notRegistered.isOn)
        XCTAssertFalse(LaunchAtLoginState.notFound.isOn)
    }
}
