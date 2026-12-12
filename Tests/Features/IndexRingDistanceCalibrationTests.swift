import GestureCore
import XCTest
@testable import FourGesture

final class IndexRingDistanceCalibrationTests: XCTestCase {
    private static let trackpad = TouchDeviceID(rawValue: 1)
    private static let otherTrackpad = TouchDeviceID(rawValue: 2)
    private static let restingX = 0.3

    func testMidpointOfWidestNearPairAndNarrowestFarPair() {
        var calibration = IndexRingDistanceCalibration()
        let nearSpreads = [0.18, 0.20, 0.22, 0.25, 0.19, 0.21, 0.20, 0.23, 0.18, 0.24]
        let farSpreads = [0.40, 0.42, 0.35, 0.44, 0.41, 0.39, 0.43, 0.40, 0.38, 0.42]

        nearSpreads.forEach { touch(spread: $0, into: &calibration) }
        XCTAssertEqual(calibration.step, .indexAndRing)
        XCTAssertNil(calibration.measuredDistance)
        farSpreads.forEach { touch(spread: $0, into: &calibration) }

        XCTAssertEqual(calibration.step, .finished)
        XCTAssertEqual(try XCTUnwrap(calibration.measuredDistance), 0.30, accuracy: 0.0001)
    }

    func testEachTouchContributesTheMeanSpreadOfItsTwoFingerFrames() {
        var calibration = IndexRingDistanceCalibration()

        calibration.record(frame(xs: [Self.restingX]))
        calibration.record(frame(xs: [Self.restingX, Self.restingX + 0.2]))
        calibration.record(frame(xs: [Self.restingX, Self.restingX + 0.3]))
        calibration.record(frame(xs: [Self.restingX + 0.3]))
        calibration.record(frame(xs: []))

        XCTAssertEqual(calibration.indexAndMiddleSpreads.count, 1)
        XCTAssertEqual(try XCTUnwrap(calibration.indexAndMiddleSpreads.first), 0.25, accuracy: 0.0001)
        XCTAssertEqual(calibration.completedTouchesInStep, 1)
    }

    func testTouchesWithExtraFingersOrWithoutTwoFingersAreDiscarded() {
        var calibration = IndexRingDistanceCalibration()

        calibration.record(frame(xs: [0.2, 0.4]))
        calibration.record(frame(xs: [0.2, 0.4, 0.6]))
        calibration.record(frame(xs: []))
        calibration.record(frame(xs: [0.2]))
        calibration.record(frame(xs: []))

        XCTAssertTrue(calibration.indexAndMiddleSpreads.isEmpty)
    }

    func testFramesFromAnotherDeviceDuringATouchAreIgnored() {
        var calibration = IndexRingDistanceCalibration()

        calibration.record(frame(xs: [0.2, 0.4]))
        calibration.record(frame(xs: [0.1, 0.9], device: Self.otherTrackpad))
        calibration.record(frame(xs: [], device: Self.otherTrackpad))
        calibration.record(frame(xs: []))

        XCTAssertEqual(try XCTUnwrap(calibration.indexAndMiddleSpreads.first), 0.2, accuracy: 0.0001)
    }

    func testResultIsClampedToTheAllowedRange() {
        var calibration = IndexRingDistanceCalibration()

        (0..<IndexRingDistanceCalibration.touchesPerStep).forEach { _ in touch(spread: 0.5, into: &calibration) }
        (0..<IndexRingDistanceCalibration.touchesPerStep).forEach { _ in touch(spread: 0.7, into: &calibration) }

        XCTAssertEqual(calibration.measuredDistance, RecognitionParameters.indexRingDistanceRange.upperBound)
    }

    private func touch(spread: Double, into calibration: inout IndexRingDistanceCalibration) {
        calibration.record(frame(xs: [Self.restingX, Self.restingX + spread]))
        calibration.record(frame(xs: []))
    }

    private func frame(xs: [Double], device: TouchDeviceID = trackpad) -> TouchFrame {
        TouchFrame(
            deviceID: device,
            timestamp: 0,
            sequenceNumber: 0,
            surface: nil,
            contacts: xs.enumerated().map { index, x in
                TouchContact(id: index, phase: .touching, position: TouchPoint(x: x, y: 0.5))
            }
        )
    }
}
