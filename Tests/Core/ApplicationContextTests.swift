import GestureCore
import XCTest
@testable import FourGesture

final class ApplicationContextTests: XCTestCase {
    private static let browserSwipes: Set<GestureID> = [.trackpad(.threeSwipeLeft), .trackpad(.threeSwipeRight)]

    func testBrowsersWithTheirOwnSwipeNavigationDropThreeFingerSideSwipes() {
        XCTAssertEqual(context(cursorApplication: "com.apple.Safari").excludedGestures, Self.browserSwipes)
        XCTAssertEqual(context(cursorApplication: "org.mozilla.firefox").excludedGestures, Self.browserSwipes)
    }

    func testEmptyFinderAreaDropsWindowManipulation() {
        let finderScrollArea = ApplicationContext(
            cursor: CursorApplication(bundleIdentifier: "com.apple.finder", isOverFinderScrollArea: true)
        )

        XCTAssertEqual(finderScrollArea.excludedGestures, [.trackpad(.oneFixOneSlide)])
        XCTAssertTrue(context(cursorApplication: "com.apple.finder").excludedGestures.isEmpty)
    }

    func testOtherApplicationsKeepEveryGesture() {
        XCTAssertTrue(context(cursorApplication: "com.google.Chrome").excludedGestures.isEmpty)
        XCTAssertTrue(context(cursorApplication: nil).excludedGestures.isEmpty)
    }

    private func context(cursorApplication: String?) -> ApplicationContext {
        ApplicationContext(cursor: CursorApplication(bundleIdentifier: cursorApplication, isOverFinderScrollArea: false))
    }
}
