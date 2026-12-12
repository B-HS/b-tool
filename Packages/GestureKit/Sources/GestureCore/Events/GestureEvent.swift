import Foundation

/// Output of a ``GestureRecognizer``. The system layer turns each event into an action or a mode change.
///
/// Events returned by one call are ordered. A recognized character produces
/// `.characterDrawing(.ended(character))`, followed by `.discrete(.character(character))` only when the
/// character is in ``GestureRecognizerConfiguration/availableGestures``. `.ended(nil)` alone means that no
/// character matched.
/// ``TrackpadGesture/threeFingerClick`` and ``TrackpadGesture/fourFingerClick`` are never delivered here;
/// they arrive through ``ClickAssessment/clickGesture``.
public enum GestureEvent: Hashable, Sendable {
    /// Run the action bound to this gesture once.
    case discrete(GestureID)
    /// Window move / resize mode entered with ``TrackpadGesture/oneFixOneSlide``.
    case windowManipulation(WindowManipulationEvent)
    /// Edge auto scroll started with ``TrackpadGesture/leftSideScroll`` or ``TrackpadGesture/rightSideScroll``.
    case autoScroll(AutoScrollEvent)
    /// Feedback while a character is being drawn.
    case characterDrawing(CharacterDrawingEvent)
}

public enum WindowManipulationMode: String, Hashable, Sendable, Codable {
    case move
    case resize
}

/// Window move / resize mode. While the mode is active the window follows the mouse cursor, which the
/// user moves with one finger as usual; the recognizer only reports the mode, never cursor deltas.
public enum WindowManipulationEvent: Hashable, Sendable {
    /// The mode started. The system layer picks the window under the cursor and records the cursor position.
    case began(WindowManipulationMode)
    /// The user toggled between move and resize.
    case modeChanged(WindowManipulationMode)
    /// The mode ended by tap, physical click, repeated slide, cancellation or reset.
    case ended
}

/// The trackpad edge used by a side scroll gesture.
public enum SideScrollEdge: String, Hashable, Sendable, Codable {
    case left
    case right

    public var gesture: TrackpadGesture {
        switch self {
        case .left:
            .leftSideScroll
        case .right:
            .rightSideScroll
        }
    }
}

public enum AutoScrollEvent: Hashable, Sendable {
    case began(SideScrollEdge)
    /// Scroll amount to post now, in pixels. Positive scrolls toward the top of the content.
    case changed(verticalPixels: Double)
    case ended
}

public enum CharacterDrawingMethod: String, Hashable, Sendable, Codable {
    /// Two spread fingers draw with their midpoint. The cursor does not move while drawing.
    case twoFinger
    /// One finger draws after a two-finger start. The remaining finger would move the cursor, so the system
    /// layer records the cursor position on `.began`, hides the cursor while drawing and restores it on
    /// `.ended` or `.cancelled`.
    case oneFinger
}

/// Drawing feedback. Path points are in normalized surface coordinates (``TouchPoint``).
///
/// The overlay appears on the screen that holds the cursor when `.began` is presented and stays there until
/// the drawing ends.
public enum CharacterDrawingEvent: Hashable, Sendable {
    /// Drawing started. Two-finger drawing begins once the stroke is validated, with the points drawn so
    /// far in `path`. One-finger drawing begins as soon as the start gesture completes, with an empty
    /// `path`, so that the system layer can record the cursor before the finger moves it; the same call
    /// then returns `.extended` with the starting point.
    case began(CharacterDrawingMethod, path: [TouchPoint])
    /// A new point was appended to the path.
    case extended(TouchPoint)
    /// Show the current best candidate after a pause, or `nil` to show that nothing matches.
    case hinted(CharacterGesture?)
    /// Remove a visible hint because drawing continued.
    case hintCleared
    /// Drawing finished. `nil` means no character matched and no action runs. A matched character runs an
    /// action only through the `.discrete` event that may follow.
    case ended(CharacterGesture?)
    /// Drawing was abandoned without a result.
    case cancelled
}
