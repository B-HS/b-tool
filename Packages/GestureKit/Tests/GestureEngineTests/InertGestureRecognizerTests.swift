import XCTest
import GestureCore
import GestureEngine

final class InertGestureRecognizerTests: XCTestCase {
    func testInertRecognizerNeverEmitsOrSuppresses() {
        let configuration = GestureRecognizerConfiguration(
            settings: .defaults,
            cursorBundleIdentifier: nil,
            frontmostBundleIdentifier: nil
        )
        var recognizer = InertGestureRecognizer(configuration: configuration)
        var script = TouchFrameScript()
        script.touchDown([1: TouchPoint(x: 0.3, y: 0.5), 2: TouchPoint(x: 0.4, y: 0.5), 3: TouchPoint(x: 0.5, y: 0.5)])
        script.hold(for: 0.05)
        script.liftAll()

        XCTAssertTrue(script.play(into: &recognizer).isEmpty)
        XCTAssertEqual(recognizer.buttonDown(PhysicalClick(button: .left, timestamp: script.currentTime)), .pass)
        XCTAssertTrue(recognizer.buttonUp(PhysicalClick(button: .left, timestamp: script.currentTime)).isEmpty)
        XCTAssertEqual(
            recognizer.assessScroll(ScrollSample(
                timestamp: script.currentTime,
                verticalDelta: 3,
                horizontalDelta: 0,
                isContinuous: true
            )),
            .pass
        )
        XCTAssertTrue(recognizer.advance(to: script.currentTime + 1).isEmpty)
        XCTAssertNil(recognizer.nextDeadline)
        XCTAssertTrue(recognizer.configure(.disabled).isEmpty)
        XCTAssertEqual(recognizer.configuration, .disabled)
        XCTAssertTrue(recognizer.cancelWindowManipulation(at: script.currentTime).isEmpty)
        XCTAssertTrue(recognizer.reset().isEmpty)
    }
}
