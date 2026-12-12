import CoreGraphics
import XCTest
@testable import FourGesture

final class WindowGeometryTests: XCTestCase {
    private static let primaryScreenHeight: CGFloat = 900
    private static let appKitVisibleFrame = CGRect(x: 0, y: 60, width: 1440, height: 815)
    private static let visibleFrame = CGRect(x: 0, y: 25, width: 1440, height: 815)
    private static let originalFrame = CGRect(x: 200, y: 150, width: 640, height: 480)
    private static let userFrame = CGRect(x: 300, y: 260, width: 500, height: 400)

    func testAppKitRectsAndPointsConvertAgainstThePrimaryScreen() {
        XCTAssertEqual(
            ScreenCoordinates.displayRect(fromAppKitRect: Self.appKitVisibleFrame, primaryScreenHeight: Self.primaryScreenHeight),
            Self.visibleFrame
        )
        XCTAssertEqual(
            ScreenCoordinates.appKitPoint(fromDisplayPoint: CGPoint(x: 100, y: 25), primaryScreenHeight: Self.primaryScreenHeight),
            CGPoint(x: 100, y: 875)
        )
    }

    func testMaximizePlacementsFillTheVisibleFrameAndItsHalves() {
        XCTAssertEqual(WindowPlacementGeometry.frame(for: .maximized, in: Self.visibleFrame), Self.visibleFrame)
        XCTAssertEqual(
            WindowPlacementGeometry.frame(for: .leftHalf, in: Self.visibleFrame),
            CGRect(x: 0, y: 25, width: 720, height: 815)
        )
        XCTAssertEqual(
            WindowPlacementGeometry.frame(for: .rightHalf, in: Self.visibleFrame),
            CGRect(x: 720, y: 25, width: 720, height: 815)
        )
    }

    func testHalvesOfAnOddWidthCoverTheWholeVisibleFrame() {
        let oddFrame = CGRect(x: 1440, y: 0, width: 1921, height: 1080)

        let left = WindowPlacementGeometry.frame(for: .leftHalf, in: oddFrame)
        let right = WindowPlacementGeometry.frame(for: .rightHalf, in: oddFrame)

        XCTAssertEqual(left, CGRect(x: 1440, y: 0, width: 960, height: 1080))
        XCTAssertEqual(right, CGRect(x: 2400, y: 0, width: 961, height: 1080))
    }

    func testUnmaximizeRestoresTheFrameFromBeforeTheFirstOfConsecutivePlacements() {
        var memory = WindowPlacementMemory<String>()
        let leftHalf = WindowPlacementGeometry.frame(for: .leftHalf, in: Self.visibleFrame)

        memory.recordPlacement(of: "editor", from: Self.originalFrame, to: Self.visibleFrame)
        memory.recordPlacement(of: "editor", from: Self.visibleFrame, to: leftHalf)

        XCTAssertEqual(memory.restorationFrame(for: "editor", currentFrame: leftHalf), Self.originalFrame)
        XCTAssertNil(memory.restorationFrame(for: "editor", currentFrame: Self.originalFrame))
    }

    func testUnmaximizeForgetsAWindowTheUserChangedSinceThePlacement() {
        var memory = WindowPlacementMemory<String>()
        memory.recordPlacement(of: "editor", from: Self.originalFrame, to: Self.visibleFrame)

        XCTAssertNil(memory.restorationFrame(for: "editor", currentFrame: Self.userFrame))
        XCTAssertNil(memory.restorationFrame(for: "editor", currentFrame: Self.visibleFrame))
    }

    func testPlacingAWindowTheUserChangedStartsFromItsCurrentFrame() {
        var memory = WindowPlacementMemory<String>()

        memory.recordPlacement(of: "editor", from: Self.originalFrame, to: Self.visibleFrame)
        memory.recordPlacement(of: "editor", from: Self.userFrame, to: Self.visibleFrame)

        XCTAssertEqual(memory.restorationFrame(for: "editor", currentFrame: Self.visibleFrame), Self.userFrame)
    }

    func testRestorationToleratesSubpointDifferencesAndKeepsWindowsApart() {
        var memory = WindowPlacementMemory<String>()
        memory.recordPlacement(of: "editor", from: Self.originalFrame, to: Self.visibleFrame)
        memory.recordPlacement(of: "browser", from: Self.userFrame, to: Self.visibleFrame)

        XCTAssertEqual(
            memory.restorationFrame(for: "browser", currentFrame: Self.visibleFrame.offsetBy(dx: 0.5, dy: -0.5)),
            Self.userFrame
        )
        XCTAssertEqual(memory.restorationFrame(for: "editor", currentFrame: Self.visibleFrame), Self.originalFrame)
    }

    func testMovedOriginFollowsTheCursorFromTheStartFrame() {
        let origin = WindowManipulationGeometry.movedOrigin(
            startFrame: Self.originalFrame,
            startCursor: CGPoint(x: 400, y: 300),
            cursor: CGPoint(x: 450, y: 260)
        )

        XCTAssertEqual(origin, CGPoint(x: 250, y: 110))
    }

    func testResizeAddsTheCursorDeltaToTheCurrentSize() {
        let step = WindowManipulationGeometry.resizeStep(
            frame: Self.originalFrame,
            reference: CGPoint(x: 400, y: 300),
            cursor: CGPoint(x: 440, y: 330)
        )

        XCTAssertEqual(step, WindowResizeStep(size: CGSize(width: 680, height: 510), reference: CGPoint(x: 440, y: 330)))
    }

    func testResizeKeepsTheCursorInsideTheTopLeftEdges() {
        let step = WindowManipulationGeometry.resizeStep(
            frame: Self.originalFrame,
            reference: CGPoint(x: 260, y: 200),
            cursor: CGPoint(x: 150, y: 120)
        )

        XCTAssertEqual(step, WindowResizeStep(
            size: CGSize(width: 583, height: 433),
            reference: CGPoint(x: 203, y: 153),
            cursorCorrection: CGPoint(x: 203, y: 153)
        ))
    }

    func testResizeNeverRequestsAnEmptyWindow() {
        let step = WindowManipulationGeometry.resizeStep(
            frame: CGRect(x: 0, y: 0, width: 20, height: 20),
            reference: CGPoint(x: 500, y: 500),
            cursor: CGPoint(x: 10, y: 10)
        )

        XCTAssertEqual(step.size, CGSize(width: 1, height: 1))
    }
}
