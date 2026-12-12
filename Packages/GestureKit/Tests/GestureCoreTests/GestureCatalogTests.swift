import XCTest
@testable import GestureCore

final class GestureCatalogTests: XCTestCase {
    func testCatalogMatchesSpecificationCounts() {
        XCTAssertEqual(TrackpadGesture.allCases.count, 32)
        XCTAssertEqual(CharacterGesture.allCases.count, 39)
        XCTAssertEqual(CharacterGesture.allCases.filter(\.isLetter).count, 25)
        XCTAssertNil(CharacterGesture(rawValue: "i"))
        XCTAssertEqual(GestureID.allCases.count, 71)
    }

    func testFamiliesPartitionTrackpadGestures() {
        let countsByFamily = Dictionary(grouping: TrackpadGesture.allCases, by: \.family).mapValues(\.count)
        XCTAssertEqual(countsByFamily[.oneFix], 7)
        XCTAssertEqual(countsByFamily[.twoFix], 7)
        XCTAssertEqual(countsByFamily[.threeFinger], 8)
        XCTAssertEqual(countsByFamily[.fourFinger], 6)
        XCTAssertEqual(countsByFamily[.sequentialTouch], 2)
        XCTAssertEqual(countsByFamily[.sideScroll], 2)
    }

    func testKindsAndRequiredActions() {
        let continuous = TrackpadGesture.allCases.filter { $0.kind == .continuous }
        XCTAssertEqual(Set(continuous), [.oneFixOneSlide, .leftSideScroll, .rightSideScroll])
        let clicks = TrackpadGesture.allCases.filter { $0.kind == .physicalClick }
        XCTAssertEqual(Set(clicks), [.threeFingerClick, .fourFingerClick])
        XCTAssertEqual(TrackpadGesture.oneFixOneSlide.requiredAction, .moveResize)
        XCTAssertEqual(SideScrollEdge.left.gesture.requiredAction, .autoScroll)
        XCTAssertEqual(SideScrollEdge.right.gesture.requiredAction, .autoScroll)
    }

    func testGestureIDRawValueRoundTrip() throws {
        let rawValues = GestureID.allCases.map(\.rawValue)
        XCTAssertEqual(Set(rawValues).count, rawValues.count)
        for gesture in GestureID.allCases {
            XCTAssertEqual(GestureID(rawValue: gesture.rawValue), gesture)
        }
        XCTAssertEqual(GestureID.trackpad(.threeFingerTap).rawValue, "trackpad.threeFingerTap")
        XCTAssertEqual(GestureID.character(.slashUp).rawValue, "character.slashUp")
        XCTAssertNil(GestureID(rawValue: "threeFingerTap"))
        let data = try JSONEncoder().encode([GestureID.character(.a)])
        XCTAssertEqual(try JSONDecoder().decode([GestureID].self, from: data), [.character(.a)])
    }

    func testBuiltInActionCatalog() {
        XCTAssertEqual(BuiltInAction.allCases.count, 43)
        XCTAssertEqual(Set(BuiltInAction.allCases.filter(\.isModeAction)), [.moveResize, .autoScroll])
        let conversions = BuiltInAction.allCases.compactMap(\.clickConversion)
        XCTAssertEqual(Set(conversions), [.left, .middle, .right, .commandLeft])
        XCTAssertFalse(BuiltInAction.nextTab.isOfferedForCharacterGestures)
        XCTAssertTrue(BuiltInAction.copy.isOfferedForCharacterGestures)
        XCTAssertTrue(BuiltInAction.allCases.filter(\.isModeAction).allSatisfy { !$0.isOfferedForCharacterGestures })
    }

    func testApplicationScopes() {
        XCTAssertEqual(GestureID.trackpad(.oneFixLeftTap).applicationScope, .underCursor)
        XCTAssertEqual(GestureID.character(.b).applicationScope, .frontmost)
    }
}
