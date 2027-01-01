import GestureCore
import XCTest
@testable import BTool

@MainActor
final class WindowArrangementTests: XCTestCase {
    private static let screen = CGRect(x: 0, y: 25, width: 1441, height: 815)
    private static let window = CGRect(x: 200, y: 150, width: 640, height: 480)

    private final class WindowRecorder: FocusedWindowArranging {
        var placements: [WindowPlacement?] = []

        func arrangeFocusedWindow(_ placement: WindowPlacement?) -> Bool {
            placements.append(placement)
            return true
        }
    }

    func testHalvesAndQuartersTileTheScreenWithoutGaps() {
        let tilings: [[WindowPlacement]] = [
            [.leftHalf, .rightHalf], [.topHalf, .bottomHalf], [.topLeft, .topRight, .bottomLeft, .bottomRight],
        ]
        for placements in tilings {
            let frames = placements.map { WindowPlacementGeometry.frame(for: $0, in: Self.screen) }
            XCTAssertEqual(frames.reduce(0) { $0 + $1.width * $1.height }, Self.screen.width * Self.screen.height)
            XCTAssertEqual(frames.dropFirst().reduce(frames[0]) { $0.union($1) }, Self.screen)
        }
    }

    func testCenteredPlacementsStayInTheMiddle() {
        for placement in [WindowPlacement.centerHalf, .almostMaximized, .centered] {
            let frame = WindowPlacementGeometry.frame(for: placement, in: Self.screen, current: Self.window)
            XCTAssertEqual(frame.midX, Self.screen.midX, accuracy: 1, placement.rawValue)
            XCTAssertEqual(frame.midY, Self.screen.midY, accuracy: 1, placement.rawValue)
        }
        XCTAssertEqual(WindowPlacementGeometry.frame(for: .centered, in: Self.screen, current: Self.window).size, Self.window.size)
    }

    func testFullHeightKeepsTheWidthAndColumn() {
        XCTAssertEqual(
            WindowPlacementGeometry.frame(for: .fullHeight, in: Self.screen, current: Self.window),
            CGRect(x: 200, y: 25, width: 640, height: 815)
        )
    }

    func testResizingKeepsTheEdgesTheWindowRestsOn() {
        let left = WindowPlacementGeometry.frame(for: .leftHalf, in: Self.screen)
        let right = WindowPlacementGeometry.frame(for: .rightHalf, in: Self.screen)

        let smallerLeft = WindowPlacementGeometry.frame(for: .smaller, in: Self.screen, current: left)
        let largerRight = WindowPlacementGeometry.frame(for: .larger, in: Self.screen, current: right)

        XCTAssertEqual(smallerLeft, CGRect(x: 0, y: 25, width: left.width - 30, height: 815))
        XCTAssertEqual(largerRight.maxX, Self.screen.maxX)
        XCTAssertEqual(largerRight.width, right.width + 30)
        XCTAssertEqual(largerRight.height, 815)
    }

    func testResizingStopsAtTheScreenAndAtAQuarterOfIt() {
        XCTAssertEqual(WindowPlacementGeometry.frame(for: .larger, in: Self.screen, current: Self.screen), Self.screen)
        let small = CGRect(x: 300, y: 300, width: 200, height: 100)
        XCTAssertEqual(WindowPlacementGeometry.frame(for: .smaller, in: Self.screen, current: small), small)
    }

    func testMovingToAnotherDisplayKeepsTheShareOfTheScreen() {
        let source = CGRect(x: 0, y: 0, width: 1000, height: 800)
        let destination = CGRect(x: 1000, y: -200, width: 2000, height: 1600)

        XCTAssertEqual(
            WindowPlacementGeometry.moved(CGRect(x: 500, y: 0, width: 500, height: 800), from: source, to: destination),
            CGRect(x: 2000, y: -200, width: 1000, height: 1600)
        )
    }

    func testAWindowThatCannotShrinkIsPulledBackInside() {
        let wide = CGRect(x: 721, y: 25, width: 900, height: 815)
        XCTAssertEqual(WindowPlacementGeometry.keptInside(wide, in: Self.screen).maxX, Self.screen.maxX)
    }

    func testTheScreenHoldingMostOfTheWindowIsUsed() {
        let screens = [CGRect(x: 0, y: 0, width: 1000, height: 800), CGRect(x: 1000, y: 0, width: 1000, height: 800)]
        let frame = CGRect(x: 800, y: 100, width: 600, height: 400)
        XCTAssertEqual(WindowPlacementGeometry.indexOfScreen(holding: frame, among: screens), 1)
    }

    func testDefaultShortcutsAreUniqueAndMatchTheRequestedKeys() {
        let shortcuts = WindowArrangement.allCases.compactMap(\.defaultShortcut)
        XCTAssertEqual(Set(shortcuts).count, shortcuts.count)
        XCTAssertEqual(WindowArrangement.leftHalf.defaultShortcut?.displayString, "⌃⌥←")
        XCTAssertEqual(WindowArrangement.topRight.defaultShortcut?.displayString, "⌃⌥I")
        XCTAssertEqual(WindowArrangement.fullHeight.defaultShortcut?.displayString, "⌃⌥⇧↑")
        XCTAssertEqual(WindowArrangement.restore.defaultShortcut?.displayString, "⌃⌥⌫")
        XCTAssertEqual(WindowArrangement.previousDisplay.defaultShortcut?.displayString, "⌃⌥⌘←")
        XCTAssertNil(WindowArrangement.almostMaximized.defaultShortcut)
        XCTAssertEqual(Set(WindowArrangement.Group.allCases.flatMap(\.arrangements)), Set(WindowArrangement.allCases))
        XCTAssertEqual(WindowArrangement.allCases.filter { $0.placement == nil }, [.restore])
    }

    func testShortcutsRunChangeAndSurviveARelaunch() throws {
        let name = "com.bhs.btool.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let registrar = FakeHotkeyRegistrar()
        let windows = WindowRecorder()
        let tool = ArrangeTool(hotkeys: HotkeyCenter(registrar: registrar), windows: windows, defaults: defaults)
        let custom = Shortcut(keyCode: 5, flags: [.control, .option])
        tool.start()

        tool.setShortcut(nil, for: .leftHalf)
        tool.setShortcut(custom, for: .almostMaximized)
        try registrar.send(.pressed, XCTUnwrap(WindowArrangement.leftHalf.defaultShortcut))
        registrar.send(.pressed, custom)
        try registrar.send(.pressed, XCTUnwrap(WindowArrangement.restore.defaultShortcut))

        XCTAssertEqual(windows.placements, [.almostMaximized, nil])
        let reopened = ArrangeTool(hotkeys: HotkeyCenter(registrar: FakeHotkeyRegistrar()), windows: windows, defaults: defaults)
        XCTAssertNil(reopened.shortcut(for: .leftHalf))
        XCTAssertEqual(reopened.shortcut(for: .almostMaximized), custom)
        reopened.restoreDefaultShortcuts()
        XCTAssertEqual(reopened.shortcut(for: .leftHalf), WindowArrangement.leftHalf.defaultShortcut)
    }

    func testEveryPlacementCanBeBoundToAGesture() {
        let placements = BuiltInAction.allCases.compactMap(\.windowPlacement)
        XCTAssertEqual(Set(placements), Set(WindowPlacement.allCases))
    }
}
