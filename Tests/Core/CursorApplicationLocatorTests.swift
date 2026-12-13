import ApplicationServices
import Synchronization
import XCTest
@testable import FourGesture

@MainActor
final class CursorApplicationLocatorTests: XCTestCase {
    private static let ownProcessIdentifier: pid_t = 100
    private static let finderProcessIdentifier: pid_t = 200
    private static let safariProcessIdentifier: pid_t = 300
    private static let finderBundleIdentifier = "com.apple.finder"
    private static let safariBundleIdentifier = "com.apple.Safari"
    private static let cursor = CGPoint(x: 640, y: 480)
    private static let finder = WindowOwner(processIdentifier: finderProcessIdentifier, bundleIdentifier: finderBundleIdentifier)
    private static let safari = WindowOwner(processIdentifier: safariProcessIdentifier, bundleIdentifier: safariBundleIdentifier)
    private static let roleQueryTimeout: TimeInterval = 5

    func testOwnWindowUnderCursorKeepsTheContextWithoutAnAccessibilityQuery() async {
        let roleQueries = RoleQueryRecorder(role: kAXScrollAreaRole)
        let locator = makeLocator(
            windowOwner: WindowOwner(processIdentifier: Self.ownProcessIdentifier, bundleIdentifier: Bundle.main.bundleIdentifier),
            roleQueries: roleQueries
        )

        let cursorApplication = await locator.locate()

        XCTAssertNil(cursorApplication)
        XCTAssertEqual(roleQueries.queries, [])
    }

    func testOtherApplicationIsNamedFromItsWindowWithoutAnAccessibilityQuery() async {
        let roleQueries = RoleQueryRecorder(role: kAXScrollAreaRole)
        let locator = makeLocator(windowOwner: Self.safari, roleQueries: roleQueries)

        let cursorApplication = await locator.locate()

        XCTAssertEqual(cursorApplication, CursorApplication(bundleIdentifier: Self.safariBundleIdentifier, isOverFinderScrollArea: false))
        XCTAssertEqual(roleQueries.queries, [])
    }

    func testFinderScrollAreaIsQueriedInFinderOnlyAtTheCursor() async {
        let roleQueries = RoleQueryRecorder(role: kAXScrollAreaRole)
        let locator = makeLocator(windowOwner: Self.finder, roleQueries: roleQueries)

        let cursorApplication = await locator.locate()

        XCTAssertEqual(cursorApplication, CursorApplication(bundleIdentifier: Self.finderBundleIdentifier, isOverFinderScrollArea: true))
        XCTAssertEqual(roleQueries.queries, [RoleQuery(location: Self.cursor, processIdentifier: Self.finderProcessIdentifier)])
    }

    func testFinderElementOtherThanAScrollAreaIsNotAnEmptyArea() async {
        let locator = makeLocator(windowOwner: Self.finder, roleQueries: RoleQueryRecorder(role: kAXListRole))

        let cursorApplication = await locator.locate()

        XCTAssertEqual(cursorApplication, CursorApplication(bundleIdentifier: Self.finderBundleIdentifier, isOverFinderScrollArea: false))
    }

    func testNoWindowUnderCursorIsUnknown() async {
        let roleQueries = RoleQueryRecorder(role: kAXScrollAreaRole)
        let locator = makeLocator(windowOwner: nil, roleQueries: roleQueries)

        let cursorApplication = await locator.locate()

        XCTAssertEqual(cursorApplication, .unknown)
        XCTAssertEqual(roleQueries.queries, [])
    }

    func testMissingCursorLocationIsUnknown() async {
        let locator = CursorApplicationLocator(
            ownProcessIdentifier: Self.ownProcessIdentifier,
            cursorLocation: { nil },
            windowOwner: { _ in Self.safari },
            elementRole: { _, _ in nil }
        )

        let cursorApplication = await locator.locate()

        XCTAssertEqual(cursorApplication, .unknown)
    }

    func testRequestWhileAnAccessibilityQueryIsRunningIsSkipped() async {
        let roleQueryStarted = expectation(description: "role query started")
        let releaseRoleQuery = DispatchSemaphore(value: 0)
        let windowOwnerLookups = Atomic<Int>(0)
        let locator = CursorApplicationLocator(
            ownProcessIdentifier: Self.ownProcessIdentifier,
            cursorLocation: { Self.cursor },
            windowOwner: { _ in
                windowOwnerLookups.add(1, ordering: .relaxed)
                return Self.finder
            },
            elementRole: { _, _ in
                roleQueryStarted.fulfill()
                releaseRoleQuery.wait()
                return kAXScrollAreaRole
            }
        )

        async let firstCursorApplication = locator.locate()
        await fulfillment(of: [roleQueryStarted], timeout: Self.roleQueryTimeout)
        let skippedCursorApplication = await locator.locate()
        releaseRoleQuery.signal()

        XCTAssertNil(skippedCursorApplication)
        let finishedCursorApplication = await firstCursorApplication
        XCTAssertEqual(finishedCursorApplication, CursorApplication(bundleIdentifier: Self.finderBundleIdentifier, isOverFinderScrollArea: true))
        XCTAssertEqual(windowOwnerLookups.load(ordering: .relaxed), 1)
    }

    private func makeLocator(windowOwner: WindowOwner?, roleQueries: RoleQueryRecorder) -> CursorApplicationLocator {
        CursorApplicationLocator(
            ownProcessIdentifier: Self.ownProcessIdentifier,
            cursorLocation: { Self.cursor },
            windowOwner: { location in
                location == Self.cursor ? windowOwner : nil
            },
            elementRole: roleQueries.query(at:inApplication:)
        )
    }
}

private struct RoleQuery: Equatable {
    let location: CGPoint
    let processIdentifier: pid_t
}

private final class RoleQueryRecorder: Sendable {
    private let role: String
    private let recordedQueries = Mutex<[RoleQuery]>([])

    init(role: String) {
        self.role = role
    }

    var queries: [RoleQuery] {
        recordedQueries.withLock { $0 }
    }

    @Sendable
    func query(at location: CGPoint, inApplication processIdentifier: pid_t) -> String? {
        recordedQueries.withLock { $0.append(RoleQuery(location: location, processIdentifier: processIdentifier)) }
        return role
    }
}
