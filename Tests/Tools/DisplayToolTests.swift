import CoreGraphics
import DisplayKit
import XCTest
@testable import BTool

@MainActor
final class DisplayToolTests: XCTestCase {
    private final class FakeDisplays: DisplayRotating {
        var angle = RotationAngle.normal
        var requested: [RotationAngle] = []

        func onlineDisplays() -> [DisplayInfo] {
            [DisplayInfo(id: 1, name: "Studio", isBuiltIn: false, rotation: angle)]
        }

        func currentRotation(of display: CGDirectDisplayID) -> RotationAngle { angle }

        func setRotation(_ angle: RotationAngle, for display: CGDirectDisplayID) {
            requested.append(angle)
            self.angle = angle
        }
    }

    func testRotationIsKeptOrRevertedByTheAnswer() async {
        for (isKept, expected) in [(true, [RotationAngle.right]), (false, [.right, .normal])] {
            let displays = FakeDisplays()
            let tool = DisplayTool(manager: displays)
            tool.start()
            tool.rotate(tool.displays[0], to: .right)
            await wait { tool.confirmation != nil }
            XCTAssertEqual(tool.confirmation?.angle, .right)

            tool.resolve(keeping: isKept)
            await wait { tool.busyDisplay == nil }

            XCTAssertEqual(displays.requested, expected)
            XCTAssertNil(tool.confirmation)
            XCTAssertNil(tool.errorMessage)
        }
    }

    func testTurningTheToolOffRevertsAPendingRotation() async {
        let displays = FakeDisplays()
        let tool = DisplayTool(manager: displays)
        tool.start()
        tool.rotate(tool.displays[0], to: .left)
        await wait { tool.confirmation != nil }

        tool.stop()
        await wait { tool.busyDisplay == nil }

        XCTAssertEqual(displays.angle, .normal)
    }

    private func wait(until condition: @MainActor () -> Bool) async {
        for _ in 0..<200 where !condition() {
            try? await Task.sleep(for: .milliseconds(10))
        }
    }
}
