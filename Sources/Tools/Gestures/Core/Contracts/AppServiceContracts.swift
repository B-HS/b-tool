import Foundation
import GestureCore
import Observation

/// Loads and stores ``GestureSettings``. Implemented by the system track.
@MainActor
protocol SettingsPersisting: AnyObject {
    func load() -> GestureSettings
    /// Schedules a save of `settings`; repeated calls may be coalesced.
    func save(_ settings: GestureSettings)
    /// Writes any pending save immediately.
    func flush()
}

/// Multitouch input, event tap, recognizer pipeline and action execution. Implemented by the system track.
///
/// After ``start(with:)`` the runtime watches the Accessibility permission itself: it creates the event tap
/// when the permission is granted, removes it as soon as the permission is lost, and reports the result in
/// ``GestureRuntimeStatus/isEventTapActive``. Callers never need to call ``start(with:)`` again for that.
@MainActor
protocol GestureRuntimeControlling: AnyObject, Observable {
    var status: GestureRuntimeStatus { get }
    var systemGestureConflicts: [SystemGestureConflict] { get }
    func start(with settings: GestureSettings)
    func apply(_ settings: GestureSettings)
    func stop()
    /// Raw frames for calibration screens, delivered between ``start(with:)`` and ``stop()`` whether or not
    /// recognition is enabled. To keep gestures from firing during calibration, apply an unsaved copy of the
    /// settings with recognition turned off and apply the saved settings again afterwards. The stream ends
    /// when the caller stops iterating.
    func touchFrames() -> AsyncStream<TouchFrame>
    func openTrackpadSettings()
}

/// Accessibility permission status and onboarding actions. Implemented by the system track.
@MainActor
protocol AccessibilityPermissionControlling: AnyObject, Observable {
    var state: AccessibilityPermissionState { get }
    /// Whether the user has asked for access before, so a missing permission may be a stale entry.
    var hasRequestedAccess: Bool { get }
    func refresh()
    /// Shows the system prompt, and System Settings when it was shown before. Call only from an explicit user action.
    func requestAccess()
    /// Removes the entry that System Settings keeps for the app and asks again. An entry made for a copy
    /// with another signature stays switched on there but is not applied to this one.
    func registerAgain()
}

/// Login item registration. Implemented by the system track.
@MainActor
protocol LaunchAtLoginControlling: AnyObject, Observable {
    var state: LaunchAtLoginState { get }
    var lastErrorMessage: String? { get }
    func setEnabled(_ isEnabled: Bool)
    func refresh()
    func openSystemSettings()
}

/// On-screen feedback driven by the runtime. Implemented by the UI track, called by the system track.
/// Locations are AppKit global screen coordinates, the same space as `NSEvent.mouseLocation`.
@MainActor
protocol GestureFeedbackPresenting: AnyObject {
    /// Shows drawing feedback. On `.began` the presenter picks the screen that holds the cursor and keeps
    /// it until the drawing ends; the runtime calls it before hiding or moving the cursor.
    func present(_ event: CharacterDrawingEvent)
    func showWindowManipulation(_ mode: WindowManipulationMode, at location: CGPoint)
    func moveWindowManipulationIndicator(to location: CGPoint)
    func hideWindowManipulation()
    func presentActionFailure(_ message: String)
}

/// The system services the UI consumes, assembled once at launch.
@MainActor
struct GestureServices {
    let settings: any SettingsPersisting
    let runtime: any GestureRuntimeControlling
    let permission: any AccessibilityPermissionControlling
}
