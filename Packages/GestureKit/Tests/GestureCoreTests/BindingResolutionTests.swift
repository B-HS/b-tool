import XCTest
@testable import GestureCore

final class BindingResolutionTests: XCTestCase {
    private let safari = ApplicationIdentity(bundleIdentifier: "com.apple.Safari", displayName: "Safari")
    private let finder = ApplicationIdentity(bundleIdentifier: "com.apple.finder", displayName: "Finder")
    private let threeFingerTapMiddleClick = GestureBindingTable<TrackpadGesture>(
        global: [.threeFingerTap: GestureBinding(.builtIn(.middleClick))]
    )

    func testNewSettingsResolveNothing() {
        let settings = GestureSettings()
        XCTAssertTrue(settings.availableGestures(cursorBundleIdentifier: nil, frontmostBundleIdentifier: nil).isEmpty)
        XCTAssertTrue(GestureID.allCases.allSatisfy { gesture in
            settings.resolvedAction(for: gesture, cursorBundleIdentifier: nil, frontmostBundleIdentifier: nil) == nil
        })
    }

    func testApplicationBindingOverridesGlobal() {
        var table = threeFingerTapMiddleClick
        table.applications = [
            ApplicationGestureBindings(application: safari, bindings: [.threeFingerTap: GestureBinding(.builtIn(.closeTab))]),
        ]
        XCTAssertEqual(table.resolvedAction(for: .threeFingerTap, in: safari.bundleIdentifier), .builtIn(.closeTab))
        XCTAssertEqual(table.resolvedAction(for: .threeFingerTap, in: finder.bundleIdentifier), .builtIn(.middleClick))
        XCTAssertEqual(table.resolvedAction(for: .threeFingerTap, in: nil), .builtIn(.middleClick))
    }

    func testDisabledApplicationBindingFallsThroughToUnassignedThenGlobal() {
        var table = threeFingerTapMiddleClick
        table.applications = [
            ApplicationGestureBindings(
                application: safari,
                bindings: [.threeFingerTap: GestureBinding(.builtIn(.closeTab), isEnabled: false)]
            ),
        ]
        XCTAssertEqual(table.resolvedAction(for: .threeFingerTap, in: safari.bundleIdentifier), .builtIn(.middleClick))
        table.applications[0].unassignedGestures = UnassignedGesturesEntry()
        XCTAssertEqual(table.resolvedAction(for: .threeFingerTap, in: safari.bundleIdentifier), GestureAction.none)
        table.applications[0].unassignedGestures = UnassignedGesturesEntry(isEnabled: false)
        XCTAssertEqual(table.resolvedAction(for: .threeFingerTap, in: safari.bundleIdentifier), .builtIn(.middleClick))
    }

    func testDisabledOrMissingGlobalBindingResolvesToNil() {
        var table = threeFingerTapMiddleClick
        XCTAssertNil(table.resolvedAction(for: .fourFingerTap, in: nil))
        table.global[.threeFingerTap]?.isEnabled = false
        XCTAssertNil(table.resolvedAction(for: .threeFingerTap, in: nil))
    }

    func testCharacterGesturesResolveAgainstFrontmostApplication() {
        var settings = GestureSettings()
        settings.characterBindings.global[.b] = GestureBinding(.builtIn(.launchBrowser))
        settings.characterBindings.applications = [
            ApplicationGestureBindings(application: finder, bindings: [.b: GestureBinding(.none)]),
        ]
        XCTAssertEqual(
            settings.resolvedAction(
                for: .character(.b),
                cursorBundleIdentifier: finder.bundleIdentifier,
                frontmostBundleIdentifier: safari.bundleIdentifier
            ),
            .builtIn(.launchBrowser)
        )
        XCTAssertEqual(
            settings.resolvedAction(
                for: .character(.b),
                cursorBundleIdentifier: safari.bundleIdentifier,
                frontmostBundleIdentifier: finder.bundleIdentifier
            ),
            GestureAction.none
        )
    }

    func testRecognizerConfigurationCarriesAvailableGestures() {
        var settings = GestureSettings()
        settings.trackpadBindings = threeFingerTapMiddleClick
        settings.trackpadBindings.global[.oneFixOneSlide] = GestureBinding(.builtIn(.moveResize))
        settings.trackpadBindings.global[.leftSideScroll] = GestureBinding(.builtIn(.autoScroll))
        settings.trackpadBindings.global[.rightSideScroll] = GestureBinding(.builtIn(.zoom))
        settings.trackpadBindings.applications = [
            ApplicationGestureBindings(application: safari, unassignedGestures: UnassignedGesturesEntry()),
        ]
        settings.characterBindings.global = [
            .b: GestureBinding(.builtIn(.launchBrowser)),
            .up: GestureBinding(.builtIn(.copy)),
        ]
        let elsewhere = GestureRecognizerConfiguration(
            settings: settings,
            cursorBundleIdentifier: finder.bundleIdentifier,
            frontmostBundleIdentifier: finder.bundleIdentifier
        )
        XCTAssertTrue(elsewhere.isEnabled)
        XCTAssertEqual(elsewhere.availableGestures, [
            .trackpad(.threeFingerTap), .trackpad(.oneFixOneSlide), .trackpad(.leftSideScroll), .character(.b), .character(.up),
        ])
        let overSafari = GestureRecognizerConfiguration(
            settings: settings,
            cursorBundleIdentifier: safari.bundleIdentifier,
            frontmostBundleIdentifier: finder.bundleIdentifier
        )
        XCTAssertEqual(overSafari.availableGestures, [.character(.b), .character(.up)])
        settings.isTrackpadEnabled = false
        XCTAssertFalse(GestureRecognizerConfiguration(
            settings: settings,
            cursorBundleIdentifier: nil,
            frontmostBundleIdentifier: nil
        ).isEnabled)
    }
}
