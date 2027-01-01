import XCTest
@testable import LockKit

final class SleepAssertionTests: XCTestCase {
    var asserter: IOPMSleepAssertion!

    override func setUp() {
        super.setUp()
        asserter = IOPMSleepAssertion()
    }

    override func tearDown() {
        asserter?.release()
        asserter = nil
        super.tearDown()
    }

    func test_initialStateNotAsserted() {
        XCTAssertFalse(asserter.isAsserted)
    }

    func test_assertSetsFlag() throws {
        try asserter.assertNoSleep(reason: "test")
        XCTAssertTrue(asserter.isAsserted)
    }

    func test_releaseClearsFlag() throws {
        try asserter.assertNoSleep(reason: "test")
        asserter.release()
        XCTAssertFalse(asserter.isAsserted)
    }

    func test_doubleAssertThrows() throws {
        try asserter.assertNoSleep(reason: "test")
        XCTAssertThrowsError(try asserter.assertNoSleep(reason: "test")) { err in
            XCTAssertEqual(err as? SleepAssertionError, .alreadyAsserted)
        }
    }

    func test_releaseWithoutAssertIsNoop() {
        asserter.release()
        XCTAssertFalse(asserter.isAsserted)
    }

    func test_multipleAssertReleaseCycles() throws {
        for _ in 0..<5 {
            try asserter.assertNoSleep(reason: "test")
            XCTAssertTrue(asserter.isAsserted)
            asserter.release()
            XCTAssertFalse(asserter.isAsserted)
        }
    }

    func test_mockBehavesLikeReal() throws {
        let mock = MockSleepAsserter()
        XCTAssertFalse(mock.isAsserted)
        try mock.assertNoSleep(reason: "x")
        XCTAssertTrue(mock.isAsserted)
        XCTAssertEqual(mock.lastReason, "x")
        XCTAssertThrowsError(try mock.assertNoSleep(reason: "y"))
        mock.release()
        XCTAssertFalse(mock.isAsserted)
        XCTAssertEqual(mock.assertCount, 1)
        XCTAssertEqual(mock.releaseCount, 1)
    }

    func test_mockFailureMode() {
        let mock = MockSleepAsserter()
        mock.shouldFail = true
        XCTAssertThrowsError(try mock.assertNoSleep(reason: "x"))
        XCTAssertFalse(mock.isAsserted)
        XCTAssertEqual(mock.assertCount, 0)
    }
}
