import GestureCore
import XCTest
@testable import FourGesture

final class GestureBindingTableEditingTests: XCTestCase {
    private static let safari = ApplicationIdentity(bundleIdentifier: "com.apple.Safari", displayName: "Safari")
    private static let safariScope = BindingScope.application(bundleIdentifier: "com.apple.Safari")
    private static let tabAndMiddleClickBindings = GestureBindingTable<TrackpadGesture>(global: [
        .oneFixLeftTap: GestureBinding(.builtIn(.previousTab)),
        .threeFingerTap: GestureBinding(.builtIn(.middleClick)),
    ])

    func testAddingApplicationAppendsOnceAndRemovingDropsIt() {
        var table = GestureBindingTable<TrackpadGesture>()
        XCTAssertTrue(table.isEmpty)

        table.addApplication(Self.safari)
        table.addApplication(ApplicationIdentity(bundleIdentifier: Self.safari.bundleIdentifier, displayName: "Other"))

        XCTAssertEqual(table.applications.map(\.application), [Self.safari])
        XCTAssertTrue(table.contains(Self.safariScope))
        XCTAssertFalse(table.isEmpty)

        table.removeApplication(bundleIdentifier: Self.safari.bundleIdentifier)

        XCTAssertTrue(table.applications.isEmpty)
        XCTAssertTrue(table.isEmpty)
        XCTAssertFalse(table.contains(Self.safariScope))
        XCTAssertTrue(table.contains(.allApplications))
    }

    func testChoosingAnActionCreatesAnEnabledBindingAndReenablesADisabledOne() {
        var table = GestureBindingTable<TrackpadGesture>()
        table.addApplication(Self.safari)

        table.select(.builtIn(.nextTab), for: .threeFingerTap, in: Self.safariScope)
        XCTAssertEqual(table.binding(for: .threeFingerTap, in: Self.safariScope), GestureBinding(.builtIn(.nextTab)))

        table.setBindingEnabled(false, for: .threeFingerTap, in: Self.safariScope)
        XCTAssertEqual(table.binding(for: .threeFingerTap, in: Self.safariScope)?.isEnabled, false)

        table.select(.builtIn(.refresh), for: .threeFingerTap, in: Self.safariScope)
        XCTAssertEqual(table.binding(for: .threeFingerTap, in: Self.safariScope), GestureBinding(.builtIn(.refresh)))
        XCTAssertNil(table.binding(for: .threeFingerTap, in: .allApplications))
    }

    func testDoNothingHidesTheGlobalActionOnlyInApplicationScope() {
        var table = Self.tabAndMiddleClickBindings
        table.addApplication(Self.safari)

        table.select(.doNothing, for: .threeFingerTap, in: Self.safariScope)
        XCTAssertEqual(table.binding(for: .threeFingerTap, in: Self.safariScope), GestureBinding(.none))
        XCTAssertEqual(table.resolvedAction(for: .threeFingerTap, in: Self.safari.bundleIdentifier), GestureAction.none)

        table.select(.allApplicationsSetting, for: .threeFingerTap, in: Self.safariScope)
        XCTAssertNil(table.binding(for: .threeFingerTap, in: Self.safariScope))
        XCTAssertEqual(table.resolvedAction(for: .threeFingerTap, in: Self.safari.bundleIdentifier), .builtIn(.middleClick))

        table.select(.doNothing, for: .threeFingerTap, in: .allApplications)
        XCTAssertNil(table.binding(for: .threeFingerTap, in: .allApplications))
    }

    func testCustomRequestsDoNotChangeTheTable() {
        var table = Self.tabAndMiddleClickBindings

        table.select(.requestCustom(.keyboardShortcut), for: .oneFixLeftTap, in: .allApplications)

        XCTAssertEqual(table, Self.tabAndMiddleClickBindings)
    }

    func testEnablingWithoutABindingDoesNothing() {
        var table = GestureBindingTable<TrackpadGesture>()

        table.setBindingEnabled(true, for: .fourSwipeUp, in: .allApplications)

        XCTAssertNil(table.binding(for: .fourSwipeUp, in: .allApplications))
    }

    func testCheckStateCountsBindingsAndTheUnassignedEntry() {
        var table = GestureBindingTable<TrackpadGesture>()
        table.addApplication(Self.safari)
        XCTAssertEqual(table.checkState(of: Self.safariScope), .off)

        table.setAction(.builtIn(.nextTab), for: .oneFixRightTap, in: Self.safariScope)
        XCTAssertEqual(table.checkState(of: Self.safariScope), .on)

        table.setUnassignedGesturesEnabled(false, inApplication: Self.safari.bundleIdentifier)
        XCTAssertEqual(table.checkState(of: Self.safariScope), .mixed)

        table.setUnassignedGesturesEnabled(true, inApplication: Self.safari.bundleIdentifier)
        XCTAssertEqual(table.checkState(of: Self.safariScope), .on)

        table.setBindingEnabled(false, for: .oneFixRightTap, in: Self.safariScope)
        table.setUnassignedGesturesEnabled(false, inApplication: Self.safari.bundleIdentifier)
        XCTAssertEqual(table.checkState(of: Self.safariScope), .off)
    }

    func testToggleAllTurnsEverythingOnUnlessAlreadyAllOn() {
        var table = Self.tabAndMiddleClickBindings
        table.setBindingEnabled(false, for: .threeFingerTap, in: .allApplications)
        XCTAssertEqual(table.checkState(of: .allApplications), .mixed)

        table.toggleAll(in: .allApplications)
        XCTAssertEqual(table.checkState(of: .allApplications), .on)
        XCTAssertTrue(table.global.values.allSatisfy(\.isEnabled))

        table.toggleAll(in: .allApplications)
        XCTAssertEqual(table.checkState(of: .allApplications), .off)
        XCTAssertFalse(table.global.values.contains(where: \.isEnabled))
    }

    func testToggleAllInApplicationIncludesTheUnassignedEntry() {
        var table = GestureBindingTable<CharacterGesture>()
        table.addApplication(Self.safari)
        table.setAction(.builtIn(.copy), for: .up, in: Self.safariScope)
        table.setUnassignedGesturesEnabled(false, inApplication: Self.safari.bundleIdentifier)

        table.toggleAll(in: Self.safariScope)

        let application = table.applicationBindings(for: Self.safari.bundleIdentifier)
        XCTAssertEqual(application?.unassignedGestures, UnassignedGesturesEntry(isEnabled: true))
        XCTAssertEqual(application?.bindings[.up]?.isEnabled, true)
        XCTAssertEqual(table.checkState(of: Self.safariScope), .on)
    }

    func testApplicationIdentityComesFromTheBundleWithoutTheExtension() throws {
        let calculator = URL(filePath: "/System/Applications/Calculator.app", directoryHint: .isDirectory)

        let identity = try XCTUnwrap(ApplicationIdentity(applicationURL: calculator))

        XCTAssertEqual(identity.bundleIdentifier, "com.apple.calculator")
        XCTAssertFalse(identity.displayName.isEmpty)
        XCTAssertFalse(identity.displayName.hasSuffix(".app"))
        XCTAssertNil(ApplicationIdentity(applicationURL: URL(filePath: "/System", directoryHint: .isDirectory)))
    }
}
