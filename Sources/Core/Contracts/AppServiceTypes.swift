import Foundation
import GestureCore

enum AccessibilityPermissionState: Equatable, Sendable {
    case granted
    case notGranted
}

enum LaunchAtLoginState: Equatable, Sendable {
    case enabled
    case requiresApproval
    case notRegistered
    case notFound

    var isOn: Bool {
        self == .enabled || self == .requiresApproval
    }
}

enum MultitouchAvailability: Equatable, Sendable {
    case unknown
    case available
    case frameworkUnavailable(missingSymbols: [String])
    case noTrackpad
    /// Trackpad devices are running but deliver no frames while the trackpad is evidently in use, for
    /// example when Input Monitoring blocks them.
    case framesNotReceived
}

struct TrackpadDevice: Identifiable, Hashable, Sendable {
    let id: TouchDeviceID
    let isBuiltIn: Bool
    let surface: TouchSurface?
}

struct GestureRuntimeStatus: Equatable, Sendable {
    static let initial = GestureRuntimeStatus(
        availability: .unknown,
        devices: [],
        isRunning: false,
        isEventTapActive: false,
        lastRecognizedGesture: nil
    )

    var availability: MultitouchAvailability
    var devices: [TrackpadDevice]
    var isRunning: Bool
    var isEventTapActive: Bool
    var lastRecognizedGesture: GestureID?
}

enum SystemTrackpadGesture: String, CaseIterable, Sendable {
    case tapToClick
    case secondaryClick
    case threeFingerTapLookUp
    case threeFingerDrag
    case threeFingerHorizontalSwipe
    case threeFingerVerticalSwipe
    case fourFingerHorizontalSwipe
    case fourFingerVerticalSwipe
    case fourFingerPinch
    case fiveFingerPinch
    case twoFingerRightEdgeSwipe
    case twoFingerDoubleTapSmartZoom
}

struct SystemGestureConflict: Identifiable, Hashable, Sendable {
    let systemGesture: SystemTrackpadGesture
    let gestures: [TrackpadGesture]

    var id: SystemTrackpadGesture {
        systemGesture
    }
}
