import XCTest
@testable import LockKit

final class BiometricAuthTests: XCTestCase {

    func test_mockDefaultsToAvailableAndSucceeds() {
        let m = MockBiometricAuth()
        XCTAssertTrue(m.isAvailable)
        let exp = expectation(description: "auth")
        m.authenticate(reason: "test") { ok in
            XCTAssertTrue(ok)
            exp.fulfill()
        }
        wait(for: [exp], timeout: 1)
        XCTAssertEqual(m.authenticateCallCount, 1)
        XCTAssertEqual(m.lastReason, "test")
    }

    func test_mockFailureMode() {
        let m = MockBiometricAuth(isAvailable: true, shouldSucceed: false)
        let exp = expectation(description: "auth")
        m.authenticate(reason: "x") { ok in
            XCTAssertFalse(ok)
            exp.fulfill()
        }
        wait(for: [exp], timeout: 1)
    }

    func test_mockUnavailableStillCallsBack() {
        let m = MockBiometricAuth(isAvailable: false, shouldSucceed: false)
        XCTAssertFalse(m.isAvailable)
        let exp = expectation(description: "auth")
        m.authenticate(reason: "x") { ok in
            XCTAssertFalse(ok)
            exp.fulfill()
        }
        wait(for: [exp], timeout: 1)
    }

    func test_mockDelayHonored() {
        let m = MockBiometricAuth(isAvailable: true, shouldSucceed: true, simulateDelay: 0.1)
        let start = Date()
        let exp = expectation(description: "auth")
        m.authenticate(reason: "x") { _ in
            XCTAssertGreaterThanOrEqual(Date().timeIntervalSince(start), 0.09)
            exp.fulfill()
        }
        wait(for: [exp], timeout: 2)
    }

    func test_callCountIncrements() {
        let m = MockBiometricAuth()
        for _ in 0..<3 {
            let exp = expectation(description: "auth")
            m.authenticate(reason: "x") { _ in exp.fulfill() }
            wait(for: [exp], timeout: 1)
        }
        XCTAssertEqual(m.authenticateCallCount, 3)
    }
}
