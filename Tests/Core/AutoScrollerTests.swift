import GestureCore
import XCTest
@testable import FourGesture

@MainActor
final class AutoScrollerTests: XCTestCase {
    func testAccumulatorPostsWholePixelsAndCarriesTheRemainder() {
        var accumulator = AutoScrollAccumulator()

        XCTAssertEqual(accumulator.wholePixels(adding: 2.4), 2)
        XCTAssertEqual(accumulator.wholePixels(adding: 0.4), 0)
        XCTAssertEqual(accumulator.wholePixels(adding: 0.3), 1)
        XCTAssertEqual(accumulator.wholePixels(adding: -1.2), -1)
        XCTAssertEqual(accumulator.wholePixels(adding: -0.95), -1)
    }

    func testAccumulatorIgnoresNonFiniteAmountsAndClampsHugeOnes() {
        var accumulator = AutoScrollAccumulator()

        XCTAssertEqual(accumulator.wholePixels(adding: .nan), 0)
        XCTAssertEqual(accumulator.wholePixels(adding: .infinity), 0)
        XCTAssertEqual(accumulator.wholePixels(adding: 1e12), Int32.max)
    }

    func testScrollsArePostedOnlyBetweenBeganAndEnded() {
        let (scroller, recorder) = makeScroller()

        scroller.autoScroll(verticalPixels: 9)
        scroller.beginAutoScroll(from: .right)
        scroller.autoScroll(verticalPixels: 2.6)
        scroller.autoScroll(verticalPixels: 0.3)
        scroller.autoScroll(verticalPixels: -4.5)
        scroller.endAutoScroll()
        scroller.autoScroll(verticalPixels: 7)

        XCTAssertEqual(recorder.calls, [.postScroll(2), .postScroll(-3)])
    }

    func testEachSessionStartsWithoutTheLastRemainder() {
        let (scroller, recorder) = makeScroller()

        scroller.beginAutoScroll(from: .left)
        scroller.autoScroll(verticalPixels: 0.9)
        scroller.endAutoScroll()
        scroller.beginAutoScroll(from: .left)
        scroller.autoScroll(verticalPixels: 0.9)

        XCTAssertTrue(recorder.calls.isEmpty)
    }

    func testMissingPermissionIsPresentedAndNothingIsPosted() {
        let (scroller, recorder) = makeScroller(isAccessibilityTrusted: false)

        scroller.beginAutoScroll(from: .right)
        scroller.autoScroll(verticalPixels: 12)

        XCTAssertEqual(recorder.calls, [.presentActionFailure(ActionFailure.accessibilityPermissionMissing.message)])
    }

    private func makeScroller(isAccessibilityTrusted: Bool = true) -> (AutoScroller, RecordingActionEffects) {
        let recorder = RecordingActionEffects()
        let scroller = AutoScroller(input: recorder, presenter: recorder, isAccessibilityTrusted: { isAccessibilityTrusted })
        return (scroller, recorder)
    }
}
