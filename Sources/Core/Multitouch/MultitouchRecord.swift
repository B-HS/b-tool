import Foundation
import GestureCore

enum MultitouchRecord {
    static let byteCount = 96
    static let maximumCount = 32

    private enum Offset {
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

    static func frame(
        records: UnsafeRawPointer?,
        count: Int,
        device: TrackpadDevice,
        timestamp: TimeInterval,
        sequenceNumber: Int
    ) -> TouchFrame {
        let contacts = records.map { base in
            (0..<min(max(count, 0), maximumCount)).map { contact(at: base + $0 * byteCount) }
        } ?? []
        return TouchFrame(
            deviceID: device.id,
            timestamp: timestamp,
            sequenceNumber: sequenceNumber,
            surface: device.surface,
            contacts: contacts
        )
    }

    static func contact(at record: UnsafeRawPointer) -> TouchContact {
        func float(_ offset: Int) -> Double {
            Double(record.loadUnaligned(fromByteOffset: offset, as: Float.self))
        }
        return TouchContact(
            id: Int(record.loadUnaligned(fromByteOffset: Offset.pathIndex, as: Int32.self)),
            phase: phase(rawState: record.loadUnaligned(fromByteOffset: Offset.state, as: Int32.self)),
            position: TouchPoint(x: float(Offset.positionX), y: float(Offset.positionY)),
            velocity: TouchVelocity(dx: float(Offset.velocityX), dy: float(Offset.velocityY)),
            size: float(Offset.size),
            angle: float(Offset.angle),
            majorAxis: float(Offset.majorAxis),
            minorAxis: float(Offset.minorAxis)
        )
    }

    static func phase(rawState: Int32) -> TouchPhase {
        switch rawState {
        case 1:
            .startInRange
        case 2:
            .hoverInRange
        case 3:
            .makeTouch
        case 4:
            .touching
        case 5:
            .breakTouch
        case 6:
            .lingerInRange
        case 7:
            .outOfRange
        default:
            .notTracking
        }
    }
}
