import GestureCore
import XCTest
@testable import FourGesture

final class ClickRouterTests: XCTestCase {
    func testPassedClickLeavesItsPairAlone() {
        var router = ClickRouter()

        XCTAssertEqual(router.buttonDown(.left, decision: .pass), .pass)
        XCTAssertEqual(router.buttonDragged(.left), .pass)
        XCTAssertEqual(router.buttonUp(.left), .pass)
    }

    func testSuppressedClickDropsDownDraggedAndUp() {
        var router = ClickRouter()

        XCTAssertEqual(router.buttonDown(.left, decision: .suppress), .drop)
        XCTAssertEqual(router.buttonDragged(.left), .drop)
        XCTAssertEqual(router.buttonUp(.left), .drop)
    }

    func testConvertedClickRewritesEveryEventOfThePair() {
        var router = ClickRouter()

        XCTAssertEqual(router.buttonDown(.left, decision: .convert(.middle)), rewrite(.other, .down))
        XCTAssertEqual(router.buttonDragged(.left), rewrite(.other, .dragged))
        XCTAssertEqual(router.buttonUp(.left), rewrite(.other, .up))
    }

    func testCommandClickKeepsTheLeftButtonAndAddsCommand() {
        var router = ClickRouter()

        XCTAssertEqual(router.buttonDown(.right, decision: .convert(.commandLeft)), rewrite(.left, .down, addsCommand: true))
        XCTAssertEqual(router.buttonUp(.right), rewrite(.left, .up, addsCommand: true))
    }

    func testPairEndsAtButtonUp() {
        var router = ClickRouter()

        _ = router.buttonDown(.left, decision: .convert(.right))
        _ = router.buttonUp(.left)

        XCTAssertEqual(router.buttonDragged(.left), .pass)
        XCTAssertEqual(router.buttonUp(.left), .pass)
    }

    func testButtonsArePairedIndependently() {
        var router = ClickRouter()

        _ = router.buttonDown(.left, decision: .suppress)
        _ = router.buttonDown(.right, decision: .pass)

        XCTAssertEqual(router.buttonUp(.right), .pass)
        XCTAssertEqual(router.buttonDragged(.left), .drop)
        XCTAssertEqual(router.buttonUp(.left), .drop)
    }

    func testMiddleConversionLastsUntilItsButtonUp() {
        var router = ClickRouter()

        _ = router.buttonDown(.left, decision: .convert(.middle))
        XCTAssertTrue(router.isConvertingToMiddleClick)
        _ = router.buttonUp(.left)

        XCTAssertFalse(router.isConvertingToMiddleClick)
    }

    func testForgetDropsOnlyThatButtonsPendingPair() {
        var router = ClickRouter()
        _ = router.buttonDown(.left, decision: .convert(.middle))
        _ = router.buttonDown(.right, decision: .suppress)
        XCTAssertEqual(router.pendingButtons, [.left, .right])

        router.forget(.left)

        XCTAssertEqual(router.pendingButtons, [.right])
        XCTAssertFalse(router.isConvertingToMiddleClick)
        XCTAssertEqual(router.buttonUp(.left), .pass)
        XCTAssertEqual(router.buttonUp(.right), .drop)
    }

    private func rewrite(_ button: MouseButton, _ transition: ButtonTransition, addsCommand: Bool = false) -> ClickRoute {
        .rewrite(ClickRewrite(button: button, transition: transition, addsCommand: addsCommand))
    }
}
