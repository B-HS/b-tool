import Foundation
import GestureCore
import Synchronization
@testable import FourGesture

final class RecognizerCallLog: Sendable {
    enum Call: Hashable, Sendable {
        case configure(GestureRecognizerConfiguration)
        case process(TimeInterval)
        case advance(TimeInterval)
        case buttonDown(TimeInterval)
        case buttonUp(TimeInterval)
        case assessScroll(TimeInterval)
        case cancelWindowManipulation(TimeInterval)
        case reset
    }

    private let recordedCalls = Mutex<[Call]>([])

    var calls: [Call] {
        recordedCalls.withLock { $0 }
    }

    func record(_ call: Call) {
        recordedCalls.withLock { $0.append(call) }
    }
}

struct PipelineRecordingRecognizer: GestureRecognizer {
    static let resetMarker = GestureEvent.characterDrawing(.cancelled)

    private(set) var configuration: GestureRecognizerConfiguration
    private(set) var nextDeadline: TimeInterval?
    private let log: RecognizerCallLog
    private let clickAssessment: ClickAssessment
    private let scrollDisposition: InputDisposition
    private let deadlineDelay: TimeInterval?
    private var emittedMarkerCount = 0

    init(configuration: GestureRecognizerConfiguration) {
        self.init(configuration: configuration, log: RecognizerCallLog())
    }

    init(
        configuration: GestureRecognizerConfiguration,
        log: RecognizerCallLog,
        clickAssessment: ClickAssessment = .pass,
        scrollDisposition: InputDisposition = .pass,
        deadlineDelay: TimeInterval? = nil
    ) {
        self.configuration = configuration
        self.log = log
        self.clickAssessment = clickAssessment
        self.scrollDisposition = scrollDisposition
        self.deadlineDelay = deadlineDelay
    }

    static func marker(_ ordinal: Int, at timestamp: TimeInterval) -> GestureEvent {
        .characterDrawing(.extended(TouchPoint(x: Double(ordinal), y: timestamp)))
    }

    mutating func configure(_ configuration: GestureRecognizerConfiguration) -> [GestureEvent] {
        log.record(.configure(configuration))
        self.configuration = configuration
        return []
    }

    mutating func process(_ frame: TouchFrame) -> [GestureEvent] {
        log.record(.process(frame.timestamp))
        if let deadlineDelay {
            nextDeadline = frame.timestamp + deadlineDelay
        }
        guard !frame.contacts.isEmpty else {
            return []
        }
        return [nextMarker(at: frame.timestamp)]
    }

    mutating func advance(to timestamp: TimeInterval) -> [GestureEvent] {
        log.record(.advance(timestamp))
        guard let deadline = nextDeadline, timestamp >= deadline else {
            return []
        }
        nextDeadline = nil
        return [nextMarker(at: timestamp)]
    }

    mutating func buttonDown(_ click: PhysicalClick) -> ClickAssessment {
        log.record(.buttonDown(click.timestamp))
        return clickAssessment
    }

    mutating func buttonUp(_ click: PhysicalClick) -> [GestureEvent] {
        log.record(.buttonUp(click.timestamp))
        return [nextMarker(at: click.timestamp)]
    }

    mutating func assessScroll(_ scroll: ScrollSample) -> InputDisposition {
        log.record(.assessScroll(scroll.timestamp))
        return scrollDisposition
    }

    mutating func cancelWindowManipulation(at timestamp: TimeInterval) -> [GestureEvent] {
        log.record(.cancelWindowManipulation(timestamp))
        return []
    }

    mutating func reset() -> [GestureEvent] {
        log.record(.reset)
        return [Self.resetMarker]
    }

    private mutating func nextMarker(at timestamp: TimeInterval) -> GestureEvent {
        defer {
            emittedMarkerCount += 1
        }
        return Self.marker(emittedMarkerCount, at: timestamp)
    }
}

extension TouchPipeline {
    func outputsUntilReset() async -> [TouchPipelineOutput] {
        reset()
        var collected: [TouchPipelineOutput] = []
        for await output in outputs {
            if output == .gestureEvents([PipelineRecordingRecognizer.resetMarker]) {
                break
            }
            collected.append(output)
        }
        return collected
    }
}

extension TouchFrame {
    static func pipelineTestFrame(at timestamp: TimeInterval, contactCount: Int, device: UInt64 = 1) -> TouchFrame {
        TouchFrame(
            deviceID: TouchDeviceID(rawValue: device),
            timestamp: timestamp,
            sequenceNumber: 0,
            surface: nil,
            contacts: (0..<contactCount).map { index in
                TouchContact(id: index, phase: .touching, position: TouchPoint(x: 0.5, y: 0.5))
            }
        )
    }
}
