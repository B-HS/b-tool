import GestureCore
import XCTest
@testable import FourGesture

final class MultitouchRecordTests: XCTestCase {
    private struct RawContact {
        var pathIndex: Int32
        var state: Int32
        var position: (Float, Float)
        var velocity: (Float, Float) = (0, 0)
        var size: Float = 0
        var angle: Float = 0
        var majorAxis: Float = 0
        var minorAxis: Float = 0
    }

    private enum DocumentedOffset {
        static let frameNumber = 0
        static let timestamp = 8
        static let pathIndex = 16
        static let state = 20
        static let positionX = 32
        static let positionY = 36
        static let velocityX = 40
        static let velocityY = 44
        static let size = 48
        static let angle = 56
        static let majorAxis = 60
        static let minorAxis = 64
    }

    private static let device = TrackpadDevice(
        id: TouchDeviceID(rawValue: 42),
        isBuiltIn: true,
        surface: TouchSurface(widthMillimeters: 156, heightMillimeters: 96)
    )

    func testRecordFieldsBecomeContactValues() {
        let contact = RawContact(
            pathIndex: 7,
            state: 4,
            position: (0.25, 0.75),
            velocity: (0.5, -0.5),
            size: 1.25,
            angle: 0.5,
            majorAxis: 10,
            minorAxis: 8
        )

        let frame = makeFrame(from: [contact], timestamp: 12.5, sequenceNumber: 314)

        XCTAssertEqual(frame.deviceID, Self.device.id)
        XCTAssertEqual(frame.timestamp, 12.5)
        XCTAssertEqual(frame.sequenceNumber, 314)
        XCTAssertEqual(frame.surface, Self.device.surface)
        XCTAssertEqual(frame.contacts, [
            TouchContact(
                id: 7,
                phase: .touching,
                position: TouchPoint(x: 0.25, y: 0.75),
                velocity: TouchVelocity(dx: 0.5, dy: -0.5),
                size: 1.25,
                angle: 0.5,
                majorAxis: 10,
                minorAxis: 8
            ),
        ])
    }

    func testEveryRecordIsKeptIncludingNonContactPhases() {
        let contacts = [
            RawContact(pathIndex: 1, state: 3, position: (0.1, 0.2)),
            RawContact(pathIndex: 2, state: 5, position: (0.3, 0.4)),
            RawContact(pathIndex: 3, state: 2, position: (0.5, 0.6)),
            RawContact(pathIndex: 4, state: 7, position: (0.7, 0.8)),
        ]

        let frame = makeFrame(from: contacts, timestamp: 1, sequenceNumber: 1)

        XCTAssertEqual(frame.contacts.map(\.id), [1, 2, 3, 4])
        XCTAssertEqual(frame.contacts.map(\.phase), [.makeTouch, .breakTouch, .hoverInRange, .outOfRange])
        XCTAssertEqual(frame.contacts.filter(\.phase.isInContact).count, 2)
    }

    func testRawStatesMapToPhasesInDeviceOrder() {
        let phases = (Int32(0)...7).map(MultitouchRecord.phase(rawState:))

        XCTAssertEqual(phases, [
            .notTracking,
            .startInRange,
            .hoverInRange,
            .makeTouch,
            .touching,
            .breakTouch,
            .lingerInRange,
            .outOfRange,
        ])
        XCTAssertEqual(MultitouchRecord.phase(rawState: 99), .notTracking)
    }

    func testRecordCountIsCappedAtTheFrameworkBufferSize() {
        let contacts = (1...MultitouchRecord.maximumCount + 1).map { RawContact(pathIndex: Int32($0), state: 4, position: (0.5, 0.5)) }

        let frame = makeFrame(from: contacts, timestamp: 1, sequenceNumber: 1)

        XCTAssertEqual(frame.contacts.map(\.id), Array(1...MultitouchRecord.maximumCount))
    }

    func testMissingRecordsMakeAnEmptyFrame() {
        let frame = MultitouchRecord.frame(records: nil, count: 0, device: Self.device, timestamp: 3, sequenceNumber: 9)

        XCTAssertTrue(frame.contacts.isEmpty)
        XCTAssertEqual(frame.timestamp, 3)
    }

    private func makeFrame(from contacts: [RawContact], timestamp: TimeInterval, sequenceNumber: Int) -> TouchFrame {
        var bytes = [UInt8](repeating: 0, count: contacts.count * MultitouchRecord.byteCount)
        bytes.withUnsafeMutableBytes { buffer in
            for (index, contact) in contacts.enumerated() {
                let base = index * MultitouchRecord.byteCount
                buffer.storeBytes(of: Int32(sequenceNumber), toByteOffset: base + DocumentedOffset.frameNumber, as: Int32.self)
                buffer.storeBytes(of: timestamp, toByteOffset: base + DocumentedOffset.timestamp, as: Double.self)
                buffer.storeBytes(of: contact.pathIndex, toByteOffset: base + DocumentedOffset.pathIndex, as: Int32.self)
                buffer.storeBytes(of: contact.state, toByteOffset: base + DocumentedOffset.state, as: Int32.self)
                buffer.storeBytes(of: contact.position.0, toByteOffset: base + DocumentedOffset.positionX, as: Float.self)
                buffer.storeBytes(of: contact.position.1, toByteOffset: base + DocumentedOffset.positionY, as: Float.self)
                buffer.storeBytes(of: contact.velocity.0, toByteOffset: base + DocumentedOffset.velocityX, as: Float.self)
                buffer.storeBytes(of: contact.velocity.1, toByteOffset: base + DocumentedOffset.velocityY, as: Float.self)
                buffer.storeBytes(of: contact.size, toByteOffset: base + DocumentedOffset.size, as: Float.self)
                buffer.storeBytes(of: contact.angle, toByteOffset: base + DocumentedOffset.angle, as: Float.self)
                buffer.storeBytes(of: contact.majorAxis, toByteOffset: base + DocumentedOffset.majorAxis, as: Float.self)
                buffer.storeBytes(of: contact.minorAxis, toByteOffset: base + DocumentedOffset.minorAxis, as: Float.self)
            }
        }
        return bytes.withUnsafeBytes { buffer in
            MultitouchRecord.frame(
                records: buffer.baseAddress,
                count: contacts.count,
                device: Self.device,
                timestamp: timestamp,
                sequenceNumber: sequenceNumber
            )
        }
    }
}
