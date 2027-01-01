import XCTest
@testable import BTool

final class ThumbnailStoreTests: XCTestCase {
    private static let cell = CGSize(width: 232, height: 140)

    func testThePictureKeepsTheShapeOfTheWindow() {
        let windows = [CGSize(width: 3840, height: 2073), CGSize(width: 715, height: 900), CGSize(width: 900, height: 200)]
        for window in windows {
            let size = ThumbnailStore.pixelSize(of: window, fitting: Self.cell, scale: 2)
            XCTAssertEqual(size.width / size.height, window.width / window.height, accuracy: 0.05)
            XCTAssertLessThanOrEqual(size.width, Self.cell.width * 2)
            XCTAssertLessThanOrEqual(size.height, Self.cell.height * 2)
        }
    }

    func testAnEmptyWindowFallsBackToTheCell() {
        XCTAssertEqual(ThumbnailStore.pixelSize(of: .zero, fitting: Self.cell, scale: 1), Self.cell)
    }
}
