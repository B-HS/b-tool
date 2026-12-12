import Foundation
import GestureCore
import Synchronization

final class MultitouchBridge: Sendable {
    private static let frameStreamBufferLimit = 256

    static let contactFrameCallback: MultitouchFramework.ContactFrameCallback = { device, records, count, _, frameNumber, context in
        guard let device, let context else {
            return
        }
        Unmanaged<MultitouchBridge>.fromOpaque(context).takeUnretainedValue().receive(
            device: device,
            records: records.map { UnsafeRawPointer($0) },
            count: Int(count),
            sequenceNumber: Int(frameNumber),
            timestamp: ProcessInfo.processInfo.systemUptime
        )
    }

    private let pipeline: TouchPipeline
    private let devices = Mutex<[UInt: TrackpadDevice]>([:])
    private let frameObservers = Mutex<[UUID: AsyncStream<TouchFrame>.Continuation]>([:])

    init(pipeline: TouchPipeline) {
        self.pipeline = pipeline
    }

    func register(_ trackpad: TrackpadDevice, for device: MultitouchFramework.DeviceRef) {
        devices.withLock { $0[UInt(bitPattern: device)] = trackpad }
    }

    func unregister(_ device: MultitouchFramework.DeviceRef) {
        devices.withLock { $0[UInt(bitPattern: device)] = nil }
    }

    func unregisterAllDevices() {
        devices.withLock { $0.removeAll() }
    }

    func makeFrameStream() -> AsyncStream<TouchFrame> {
        let (stream, continuation) = AsyncStream.makeStream(
            of: TouchFrame.self,
            bufferingPolicy: .bufferingNewest(Self.frameStreamBufferLimit)
        )
        let observerID = UUID()
        continuation.onTermination = { [weak self] _ in
            self?.frameObservers.withLock { $0[observerID] = nil }
        }
        frameObservers.withLock { $0[observerID] = continuation }
        return stream
    }

    func receive(
        device: MultitouchFramework.DeviceRef,
        records: UnsafeRawPointer?,
        count: Int,
        sequenceNumber: Int,
        timestamp: TimeInterval
    ) {
        guard let trackpad = devices.withLock({ $0[UInt(bitPattern: device)] }) else {
            return
        }
        let frame = MultitouchRecord.frame(
            records: records,
            count: count,
            device: trackpad,
            timestamp: timestamp,
            sequenceNumber: sequenceNumber
        )
        frameObservers.withLock { observers in
            for observer in observers.values {
                observer.yield(frame)
            }
        }
        pipeline.process(frame)
    }
}
