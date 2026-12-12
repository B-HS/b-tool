import GestureCore
import XCTest
@testable import FourGesture

final class MultitouchBridgeTests: XCTestCase {
    private static let trackpad = TrackpadDevice(id: TouchDeviceID(rawValue: 7), isBuiltIn: true, surface: nil)

    func testEveryFrameOfARegisteredDeviceReachesThePipelineIncludingEmptyOnes() throws {
        let log = RecognizerCallLog()
        let bridge = MultitouchBridge(pipeline: TouchPipeline { PipelineRecordingRecognizer(configuration: $0, log: log) })
        let registeredDevice = try XCTUnwrap(UnsafeMutableRawPointer(bitPattern: 0x1000))
        let unknownDevice = try XCTUnwrap(UnsafeMutableRawPointer(bitPattern: 0x2000))
        bridge.register(Self.trackpad, for: registeredDevice)

        bridge.receive(device: registeredDevice, records: nil, count: 0, sequenceNumber: 1, timestamp: 1)
        bridge.receive(device: unknownDevice, records: nil, count: 0, sequenceNumber: 1, timestamp: 2)
        bridge.receive(device: registeredDevice, records: nil, count: 0, sequenceNumber: 2, timestamp: 3)
        bridge.unregisterAllDevices()
        bridge.receive(device: registeredDevice, records: nil, count: 0, sequenceNumber: 3, timestamp: 4)

        XCTAssertEqual(log.calls, [.process(1), .process(3)])
    }
}
