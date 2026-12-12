import GestureCore
import XCTest
@testable import FourGesture

final class ActionPickerOptionsTests: XCTestCase {
    private static let safariScope = BindingScope.application(bundleIdentifier: ActionPickerOptions.safariBundleIdentifier)
    private static let finderScope = BindingScope.application(bundleIdentifier: "com.apple.finder")

    func testModeGesturesOfferOnlyTheirModeAction() {
        let windowOptions = ActionPickerOptions(gesture: .trackpad(.oneFixOneSlide), scope: .allApplications)
        let scrollOptions = ActionPickerOptions(gesture: .trackpad(.rightSideScroll), scope: Self.finderScope)

        XCTAssertEqual(offeredActions(windowOptions), [.moveResize])
        XCTAssertEqual(offeredActions(scrollOptions), [.autoScroll])
        XCTAssertFalse(windowOptions.offersCustomActions)
        XCTAssertFalse(scrollOptions.offersCustomActions)
    }

    func testOtherTrackpadGesturesOfferEveryNonModeActionExceptSafariTabSelection() {
        let options = ActionPickerOptions(gesture: .trackpad(.threeFingerClick), scope: .allApplications)

        let expected = BuiltInAction.allCases.filter { !$0.isModeAction && $0 != .selectTabAboveCursor }
        XCTAssertEqual(offeredActions(options), expected)
        XCTAssertTrue(options.offersCustomActions)
        XCTAssertTrue(offeredActions(options).contains(.brightnessUp))
    }

    func testSelectTabAboveCursorIsOfferedOnlyForSafari() {
        let safariOptions = ActionPickerOptions(gesture: .trackpad(.twoFixMiddleDoubleTap), scope: Self.safariScope)
        let finderOptions = ActionPickerOptions(gesture: .trackpad(.twoFixMiddleDoubleTap), scope: Self.finderScope)

        XCTAssertTrue(offeredActions(safariOptions).contains(.selectTabAboveCursor))
        XCTAssertFalse(offeredActions(finderOptions).contains(.selectTabAboveCursor))
    }

    func testCharacterGesturesOfferOnlyCharacterActions() {
        let options = ActionPickerOptions(gesture: .character(.s), scope: Self.safariScope)

        let offered = offeredActions(options)
        XCTAssertEqual(offered, BuiltInAction.allCases.filter(\.isOfferedForCharacterGestures))
        XCTAssertFalse(offered.contains(.nextTab))
        XCTAssertFalse(offered.contains(.selectTabAboveCursor))
        XCTAssertFalse(offered.contains(.middleClick))
        XCTAssertTrue(offered.contains(.launchpad))
        XCTAssertTrue(options.offersCustomActions)
    }

    func testSectionsFollowCategoryOrderAndKeepTheCurrentUnofferedAction() {
        let options = ActionPickerOptions(gesture: .trackpad(.fourFingerTap), scope: .allApplications)

        let sections = options.sections(keeping: .builtIn(.selectTabAboveCursor))

        XCTAssertEqual(sections.map(\.category), [.tab, .editing, .window, .system, .scroll, .mouse, .media, .launch])
        XCTAssertTrue(sections[0].actions.contains(.selectTabAboveCursor))
    }

    func testChoiceReflectsTheScopeAndTheBinding() {
        let global = ActionPickerOptions(gesture: .trackpad(.threeFingerTap), scope: .allApplications)
        let safari = ActionPickerOptions(gesture: .trackpad(.threeFingerTap), scope: Self.safariScope)
        let shortcut = GestureAction.keyboardShortcut(KeyboardShortcut(keyCode: 40, modifiers: .command))

        XCTAssertEqual(global.choice(for: nil), .doNothing)
        XCTAssertEqual(safari.choice(for: nil), .allApplicationsSetting)
        XCTAssertEqual(safari.choice(for: GestureBinding(.none)), .doNothing)
        XCTAssertEqual(safari.choice(for: GestureBinding(.builtIn(.copy), isEnabled: false)), .builtIn(.copy))
        XCTAssertEqual(safari.choice(for: GestureBinding(shortcut)), .custom(shortcut))
        XCTAssertFalse(global.offersAllApplicationsSetting)
        XCTAssertTrue(safari.offersAllApplicationsSetting)
    }

    func testWebsiteAddressIsTrimmedAndGetsADefaultScheme() {
        XCTAssertEqual(WebsiteAddress.normalized("  www.example.com \n"), "http://www.example.com")
        XCTAssertEqual(WebsiteAddress.normalized("https://example.com/path"), "https://example.com/path")
        XCTAssertNil(WebsiteAddress.normalized("   "))
    }

    private func offeredActions(_ options: ActionPickerOptions) -> [BuiltInAction] {
        options.sections(keeping: .doNothing).flatMap(\.actions)
    }
}
