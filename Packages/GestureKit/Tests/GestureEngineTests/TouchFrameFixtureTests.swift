import XCTest
import GestureCore
import GestureEngine

final class TouchFrameFixtureTests: XCTestCase {
    private static let fixtureDirectory = "Fixtures"
    private static let timestampAccuracy = 1e-9

    func testFixtureMatchesScriptedTap() throws {
        let url = try XCTUnwrap(Bundle.module.url(
            forResource: "one-finger-tap",
            withExtension: "json",
            subdirectory: Self.fixtureDirectory
        ))
        let recorded = try JSONDecoder().decode([TouchFrame].self, from: Data(contentsOf: url))
        var script = TouchFrameScript()
        script.touchDown(1, at: TouchPoint(x: 0.3, y: 0.5))
        script.hold(for: 0.016)
        script.lift(1)

        XCTAssertEqual(recorded.map(\.contacts), script.frames.map(\.contacts))
        XCTAssertEqual(recorded.map(\.sequenceNumber), script.frames.map(\.sequenceNumber))
        XCTAssertEqual(recorded.map(\.surface), script.frames.map(\.surface))
        XCTAssertEqual(recorded.map(\.deviceID), script.frames.map(\.deviceID))
        for (recordedFrame, scriptedFrame) in zip(recorded, script.frames) {
            XCTAssertEqual(recordedFrame.timestamp, scriptedFrame.timestamp, accuracy: Self.timestampAccuracy)
        }
    }
}
