import Foundation

public enum MouseButton: String, Hashable, Sendable, Codable {
    case left
    case right
    case other
}

/// A physical button transition seen by the event tap. Synthetic events posted by FourGesture itself
/// must not be reported.
public struct PhysicalClick: Hashable, Sendable {
    public var button: MouseButton
    /// Seconds on the same clock as ``TouchFrame/timestamp``. The system layer reads
    /// `ProcessInfo.processInfo.systemUptime` when the event tap callback starts instead of converting the
    /// `CGEvent` timestamp, whose unit is not reliable across hardware.
    public var timestamp: TimeInterval

    public init(button: MouseButton, timestamp: TimeInterval) {
        self.button = button
        self.timestamp = timestamp
    }
}

/// Whether the event tap lets a native input event through.
public enum InputDisposition: String, Hashable, Sendable {
    case pass
    case suppress
}

/// The recognizer's verdict on a button-down, returned synchronously on the event tap thread.
///
/// Rules for the system layer:
/// 1. Deliver ``events`` through the ordered event channel whatever the ``disposition``, before acting on
///    the rest of the assessment.
/// 2. ``disposition`` `.suppress` wins: drop the down event and its matching dragged and up events.
/// 3. Otherwise, when ``clickGesture`` is set, resolve its action. A click-convertible action
///    (``BuiltInAction/clickConversion``) rewrites the down, dragged and up events in place; any other
///    action drops them and runs the action; no action lets them pass. Resolution uses only the settings
///    and cursor application snapshot held with the recognizer, never an Accessibility query or the main
///    actor, so the event tap callback stays short.
/// 4. Otherwise pass the event.
public struct ClickAssessment: Hashable, Sendable {
    public static let pass = ClickAssessment(disposition: .pass, clickGesture: nil, events: [])

    public var disposition: InputDisposition
    /// ``TrackpadGesture/threeFingerClick`` or ``TrackpadGesture/fourFingerClick`` when the button went
    /// down with that many fingers on the surface; `nil` otherwise. Reported regardless of bindings.
    public var clickGesture: TrackpadGesture?
    /// Events caused by the click, such as ending window manipulation or cancelling drawing, or settled
    /// by its timestamp, such as a confirmed Four-Finger Tap. They come with either disposition.
    public var events: [GestureEvent]

    public init(disposition: InputDisposition, clickGesture: TrackpadGesture?, events: [GestureEvent]) {
        self.disposition = disposition
        self.clickGesture = clickGesture
        self.events = events
    }
}

/// A native scroll event seen by the event tap.
public struct ScrollSample: Hashable, Sendable {
    /// Seconds on the same clock as ``TouchFrame/timestamp``, read like ``PhysicalClick/timestamp``.
    public var timestamp: TimeInterval
    /// Vertical delta, positive toward the top of the content (the sign used by ``AutoScrollEvent``).
    public var verticalDelta: Double
    /// Horizontal delta, positive toward the leading edge of the content.
    public var horizontalDelta: Double
    /// `true` for trackpad-style continuous scrolling, `false` for wheel steps.
    public var isContinuous: Bool

    public init(timestamp: TimeInterval, verticalDelta: Double, horizontalDelta: Double, isContinuous: Bool) {
        self.timestamp = timestamp
        self.verticalDelta = verticalDelta
        self.horizontalDelta = horizontalDelta
        self.isContinuous = isContinuous
    }
}
