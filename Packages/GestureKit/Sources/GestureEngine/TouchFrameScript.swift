import Foundation
import GestureCore

/// Builds deterministic ``TouchFrame`` sequences for recognizer tests.
///
/// Every emitting step appends frames spaced by ``frameInterval``; durations are rounded to whole
/// intervals. A finger is in `makeTouch` in the frame emitted by ``touchDown(_:size:majorAxis:minorAxis:angle:)``, `touching`
/// afterwards, and `breakTouch` in the frame emitted by ``lift(_:)``. After the last finger lifts one
/// empty frame follows, as the device does.
public struct TouchFrameScript: Sendable {
    public static let defaultFrameInterval: TimeInterval = 0.008
    public static let defaultContactSize = 1.0
    public static let defaultDeviceID = TouchDeviceID(rawValue: 1)
    public static let defaultSurface = TouchSurface(widthMillimeters: 156, heightMillimeters: 96)

    public let frameInterval: TimeInterval
    public let deviceID: TouchDeviceID
    public let surface: TouchSurface?
    public private(set) var frames: [TouchFrame] = []
    /// Timestamp the next frame will carry.
    public private(set) var currentTime: TimeInterval
    private var contacts: [TouchContact] = []
    private var nextSequenceNumber = 0

    public init(
        startTime: TimeInterval = 0,
        frameInterval: TimeInterval = defaultFrameInterval,
        deviceID: TouchDeviceID = defaultDeviceID,
        surface: TouchSurface? = defaultSurface
    ) {
        self.currentTime = startTime
        self.frameInterval = frameInterval
        self.deviceID = deviceID
        self.surface = surface
    }

    /// Ids of the fingers currently on the surface, in touch-down order.
    public var activeFingerIDs: [Int] {
        contacts.map(\.id)
    }

    /// Places new fingers at the same instant and emits one frame. The ellipse axes and angle describe the
    /// contact shape; a large difference between the axes marks a palm.
    public mutating func touchDown(
        _ fingers: [Int: TouchPoint],
        size: Double = defaultContactSize,
        majorAxis: Double = 0,
        minorAxis: Double = 0,
        angle: Double = 0
    ) {
        for (id, position) in fingers.sorted(by: { $0.key < $1.key }) {
            precondition(!contacts.contains { $0.id == id }, "Finger \(id) is already down")
            contacts.append(TouchContact(
                id: id,
                phase: .makeTouch,
                position: position,
                size: size,
                angle: angle,
                majorAxis: majorAxis,
                minorAxis: minorAxis
            ))
        }
        emitFrame()
        contacts = contacts.map { contact in
            var touching = contact
            touching.phase = .touching
            return touching
        }
    }

    public mutating func touchDown(
        _ id: Int,
        at position: TouchPoint,
        size: Double = defaultContactSize,
        majorAxis: Double = 0,
        minorAxis: Double = 0,
        angle: Double = 0
    ) {
        touchDown([id: position], size: size, majorAxis: majorAxis, minorAxis: minorAxis, angle: angle)
    }

    /// Moves the listed fingers in straight lines to their targets over `duration`, emitting one frame per
    /// interval. Other fingers stay still.
    public mutating func move(_ targets: [Int: TouchPoint], over duration: TimeInterval) {
        let starts = Dictionary(uniqueKeysWithValues: contacts.map { ($0.id, $0.position) })
        precondition(targets.keys.allSatisfy { starts[$0] != nil }, "Only fingers that are down can move")
        let steps = frameCount(for: duration, minimum: 1)
        for step in 1...steps {
            let progress = Double(step) / Double(steps)
            contacts = contacts.map { contact in
                guard let target = targets[contact.id], let start = starts[contact.id] else {
                    return Self.stopped(contact)
                }
                let position = TouchPoint(
                    x: start.x + (target.x - start.x) * progress,
                    y: start.y + (target.y - start.y) * progress
                )
                var moved = contact
                moved.velocity = TouchVelocity(
                    dx: (position.x - contact.position.x) / frameInterval,
                    dy: (position.y - contact.position.y) / frameInterval
                )
                moved.position = position
                return moved
            }
            emitFrame()
        }
    }

    public mutating func move(_ id: Int, to position: TouchPoint, over duration: TimeInterval) {
        move([id: position], over: duration)
    }

    /// Keeps every finger still for `duration`, emitting one frame per interval.
    public mutating func hold(for duration: TimeInterval) {
        contacts = contacts.map(Self.stopped)
        for _ in 0..<frameCount(for: duration, minimum: 0) {
            emitFrame()
        }
    }

    /// Lifts fingers: emits one frame with them in `breakTouch`, then an empty frame if none remain.
    public mutating func lift(_ ids: [Int]) {
        guard !ids.isEmpty else {
            return
        }
        precondition(ids.allSatisfy { id in contacts.contains { $0.id == id } }, "Only fingers that are down can lift")
        contacts = contacts.map { contact in
            var lifted = Self.stopped(contact)
            if ids.contains(contact.id) {
                lifted.phase = .breakTouch
            }
            return lifted
        }
        emitFrame()
        contacts.removeAll { ids.contains($0.id) }
        if contacts.isEmpty {
            emitFrame()
        }
    }

    public mutating func lift(_ id: Int) {
        lift([id])
    }

    public mutating func liftAll() {
        lift(activeFingerIDs)
    }

    /// Advances time without emitting frames, as when no finger touches the surface.
    public mutating func wait(_ duration: TimeInterval) {
        currentTime += duration
    }

    /// Feeds every frame to `recognizer` in order and returns all emitted events.
    public func play<Recognizer: GestureRecognizer>(into recognizer: inout Recognizer) -> [GestureEvent] {
        frames.flatMap { recognizer.process($0) }
    }

    private mutating func emitFrame() {
        frames.append(TouchFrame(
            deviceID: deviceID,
            timestamp: currentTime,
            sequenceNumber: nextSequenceNumber,
            surface: surface,
            contacts: contacts
        ))
        nextSequenceNumber += 1
        currentTime += frameInterval
    }

    private func frameCount(for duration: TimeInterval, minimum: Int) -> Int {
        max(minimum, Int((duration / frameInterval).rounded()))
    }

    private static func stopped(_ contact: TouchContact) -> TouchContact {
        var stopped = contact
        stopped.velocity = .zero
        return stopped
    }
}
