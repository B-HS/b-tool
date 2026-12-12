import Foundation

/// A deterministic gesture state machine.
///
/// Conformers are value types with no locks, no I/O and no clock reads: output depends only on the
/// sequence of calls and the timestamps passed in. Callers invoke all requirements from one serial
/// context (for example inside one `Mutex`), from any thread. Every call should return quickly because the
/// event tap callback waits on ``buttonDown(_:)`` and ``assessScroll(_:)``.
///
/// Timestamps of frames, clicks, scrolls, ``advance(to:)`` and ``cancelWindowManipulation(at:)`` share one
/// monotonic clock in seconds. Frames from several devices, the event tap and the timer reach the serial
/// context slightly out of order, so the caller clamps every timestamp to be no earlier than the previous
/// one it passed. Conformers therefore see non-decreasing timestamps, and equal timestamps are normal.
/// Conformers handle every call regardless of its timestamp and never drop one as stale. The only
/// exception is ``advance(to:)``, which does nothing when its timestamp is not later than the latest one
/// seen.
///
/// "The latest timestamp seen" is the latest one passed to any requirement except
/// ``assessScroll(_:)``, which can return no events and therefore neither settles deadlines nor moves
/// that timestamp.
///
/// Continuous events are paired: every `began` is followed by exactly one terminal event (`ended`, or
/// `cancelled` for drawing), and no intermediate or terminal event is emitted without a preceding `began`.
public protocol GestureRecognizer: Sendable {
    init(configuration: GestureRecognizerConfiguration)

    var configuration: GestureRecognizerConfiguration { get }

    /// The earliest timestamp at which a timed decision is due, or `nil` when none is pending. When not
    /// `nil` it is later than the latest timestamp seen. Any call other than ``assessScroll(_:)`` whose
    /// timestamp is at or after the deadline settles it first, so the caller only needs ``advance(to:)``
    /// when no other input arrives by then.
    var nextDeadline: TimeInterval? { get }

    /// Replaces the configuration.
    ///
    /// ``GestureRecognizerConfiguration/availableGestures`` only gates the start of continuous gestures, so a
    /// changed set never ends a gesture in progress. Window manipulation, auto scroll and drawing in progress
    /// end only when ``GestureRecognizerConfiguration/isEnabled`` turns `false`; drawing also ends when
    /// character recognition or the drawing method in use turns off. Returns the terminal events of the
    /// gestures it ended.
    mutating func configure(_ configuration: GestureRecognizerConfiguration) -> [GestureEvent]

    /// Consumes one frame from any device.
    ///
    /// The caller delivers every frame of every device, including the final frame without contacts that a
    /// device sends after its last finger lifts. A device that touched while another device held the input
    /// is ignored until that empty frame arrives, so a missing one would leave the device ignored until
    /// ``reset()``.
    mutating func process(_ frame: TouchFrame) -> [GestureEvent]

    /// Lets time pass without a frame, for decisions that depend on elapsed time. Does nothing when
    /// `timestamp` is not later than the latest timestamp seen.
    mutating func advance(to timestamp: TimeInterval) -> [GestureEvent]

    /// A physical button went down. Called on the event tap thread before the event is delivered.
    ///
    /// While a One-Fix tap is pending or has just fired, only a left button press is suppressed; right and
    /// other buttons pass.
    mutating func buttonDown(_ click: PhysicalClick) -> ClickAssessment

    /// A physical button went up. Whether the up event passes is decided by the system layer from the
    /// matching ``buttonDown(_:)`` result.
    mutating func buttonUp(_ click: PhysicalClick) -> [GestureEvent]

    /// Decides whether a native scroll event passes, for example to drop scrolling that fights auto scroll
    /// or continuous scrolling that happens during a three-finger swipe. It neither settles deadlines nor
    /// moves the latest timestamp seen.
    mutating func assessScroll(_ scroll: ScrollSample) -> InputDisposition

    /// Ends window manipulation because the system layer could not continue it (no target window, resize
    /// failure). Returns `.windowManipulation(.ended)` when the mode was active.
    mutating func cancelWindowManipulation(at timestamp: TimeInterval) -> [GestureEvent]

    /// Drops all touch state. Returns events that end active continuous gestures and drawing. The caller
    /// invokes it on sleep, whenever it rebuilds the device list and when the trackpad switch turns off.
    mutating func reset() -> [GestureEvent]
}
