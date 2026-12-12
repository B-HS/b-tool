import XCTest
import GestureCore
import GestureEngine

final class TouchFrameScriptTests: XCTestCase {
    func testTapProducesMakeTouchTouchingBreakTouchAndEmptyFrame() {
        var script = TouchFrameScript()
        script.touchDown(1, at: TouchPoint(x: 0.3, y: 0.5))
        script.hold(for: 0.016)
        script.lift(1)
        let phases = script.frames.map { $0.contacts.map(\.phase) }
        XCTAssertEqual(phases, [[.makeTouch], [.touching], [.touching], [.breakTouch], []])
        XCTAssertEqual(script.frames.map(\.sequenceNumber), [0, 1, 2, 3, 4])
        XCTAssertEqual(script.frames.last?.timestamp ?? 0, 0.032, accuracy: 1e-9)
        XCTAssertTrue(script.activeFingerIDs.isEmpty)
    }

    func testMoveInterpolatesListedFingersOnly() throws {
        var script = TouchFrameScript(startTime: 10)
        script.touchDown([1: TouchPoint(x: 0.2, y: 0.2), 2: TouchPoint(x: 0.5, y: 0.5)])
        script.move(2, to: TouchPoint(x: 0.5, y: 0.9), over: 0.04)
        let last = try XCTUnwrap(script.frames.last)
        XCTAssertEqual(script.frames.count, 6)
        XCTAssertEqual(last.contacts.map(\.id), [1, 2])
        XCTAssertEqual(last.contacts[0].position, TouchPoint(x: 0.2, y: 0.2))
        XCTAssertEqual(last.contacts[1].position.y, 0.9, accuracy: 1e-9)
        XCTAssertEqual(last.contacts[1].velocity.dy, 0.08 / 0.008, accuracy: 1e-9)
        XCTAssertEqual(last.contacts[0].velocity, .zero)
    }

    func testWaitAdvancesTimeWithoutFrames() {
        var script = TouchFrameScript()
        script.touchDown(1, at: TouchPoint(x: 0.5, y: 0.5))
        script.liftAll()
        let frameCount = script.frames.count
        script.wait(1)
        script.touchDown(1, at: TouchPoint(x: 0.5, y: 0.5))
        XCTAssertEqual(script.frames.count, frameCount + 1)
        XCTAssertEqual(script.frames.last?.timestamp ?? 0, 1.024, accuracy: 1e-9)
    }
}
