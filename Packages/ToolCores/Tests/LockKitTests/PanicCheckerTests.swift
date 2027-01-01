import XCTest
@testable import LockKit

final class PanicCheckerTests: XCTestCase {

    func test_noPanicByDefault() {
        let c = PanicChecker(env: FakeEnvironment(), fs: FakeFileSystem(), sentinelPath: "/tmp/x")
        XCTAssertFalse(c.shouldPanic())
    }

    func test_envFlagOneTriggers() {
        let env = FakeEnvironment([PanicChecker.envVar: "1"])
        let c = PanicChecker(env: env, fs: FakeFileSystem(), sentinelPath: "/tmp/x")
        XCTAssertTrue(c.shouldPanic())
    }

    func test_envFlagOtherValueDoesNotTrigger() {
        for v in ["0", "true", "yes", "", " "] {
            let env = FakeEnvironment([PanicChecker.envVar: v])
            let c = PanicChecker(env: env, fs: FakeFileSystem(), sentinelPath: "/tmp/x")
            XCTAssertFalse(c.shouldPanic(), "value '\(v)' must not trigger")
        }
    }

    func test_sentinelFileTriggers() {
        let fs = FakeFileSystem(["/tmp/panic-sentinel"])
        let c = PanicChecker(env: FakeEnvironment(), fs: fs, sentinelPath: "/tmp/panic-sentinel")
        XCTAssertTrue(c.shouldPanic())
    }

    func test_consumeSentinelRemovesFile() {
        let fs = FakeFileSystem(["/tmp/panic-sentinel"])
        let c = PanicChecker(env: FakeEnvironment(), fs: fs, sentinelPath: "/tmp/panic-sentinel")
        c.consumeSentinel()
        XCTAssertEqual(fs.removed, ["/tmp/panic-sentinel"])
        XCTAssertFalse(c.shouldPanic())
    }

    func test_consumeSentinelWhenAbsentIsNoop() {
        let fs = FakeFileSystem()
        let c = PanicChecker(env: FakeEnvironment(), fs: fs, sentinelPath: "/tmp/no-such-file")
        c.consumeSentinel()
        XCTAssertTrue(fs.removed.isEmpty)
    }

    func test_envBeatsAbsenceOfSentinel() {
        let env = FakeEnvironment([PanicChecker.envVar: "1"])
        let c = PanicChecker(env: env, fs: FakeFileSystem(), sentinelPath: "/tmp/x")
        XCTAssertTrue(c.shouldPanic())
    }

    func test_eitherSourceTriggers() {
        let env = FakeEnvironment([PanicChecker.envVar: "1"])
        let fs = FakeFileSystem(["/tmp/x"])
        let c = PanicChecker(env: env, fs: fs, sentinelPath: "/tmp/x")
        XCTAssertTrue(c.shouldPanic())
    }

    func test_defaultSentinelPathIsInHome() {
        XCTAssertTrue(PanicChecker.defaultSentinelPath.hasPrefix(NSHomeDirectory()))
        XCTAssertTrue(PanicChecker.defaultSentinelPath.hasSuffix(".screenlock-panic"))
    }
}
