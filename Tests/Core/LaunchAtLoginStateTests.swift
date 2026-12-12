import ServiceManagement
import XCTest
@testable import FourGesture

final class LaunchAtLoginStateTests: XCTestCase {
    func testServiceStatusMapsToState() {
        XCTAssertEqual(LaunchAtLoginState(status: .enabled), .enabled)
        XCTAssertEqual(LaunchAtLoginState(status: .requiresApproval), .requiresApproval)
        XCTAssertEqual(LaunchAtLoginState(status: .notRegistered), .notRegistered)
        XCTAssertEqual(LaunchAtLoginState(status: .notFound), .notFound)
    }

    func testPendingApprovalCountsAsOn() {
        XCTAssertTrue(LaunchAtLoginState(status: .requiresApproval).isOn)
        XCTAssertFalse(LaunchAtLoginState(status: .notFound).isOn)
    }
}
