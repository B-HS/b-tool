import AppKit
import Foundation
import GestureCore

enum SystemTrackpadPreferences {
    private static let domains = [
        "com.apple.AppleMultitouchTrackpad",
        "com.apple.driver.AppleBluetoothMultitouch.trackpad",
    ]
    private static let settingsURL = URL(string: "x-apple.systempreferences:com.apple.Trackpad-Settings.extension")

    static func enabledGestures() -> Set<SystemTrackpadGesture> {
        for domain in domains {
            CFPreferencesAppSynchronize(domain as CFString)
        }
        return Set(SystemTrackpadGesture.allCases.filter { gesture in
            let values = domains.compactMap { domain in
                CFPreferencesCopyAppValue(gesture.preferenceKey as CFString, domain as CFString) as? NSNumber
            }
            guard !values.isEmpty else {
                return gesture.isEnabledWhenUnset
            }
            return values.contains { $0.intValue != 0 }
        })
    }

    static func conflicts(
        settings: GestureSettings,
        enabledSystemGestures: Set<SystemTrackpadGesture>
    ) -> [SystemGestureConflict] {
        guard settings.isRecognitionActive else {
            return []
        }
        return SystemTrackpadGesture.allCases.compactMap { systemGesture in
            guard enabledSystemGestures.contains(systemGesture) else {
                return nil
            }
            let gestures = systemGesture.overlappingGestures.filter(settings.hasEffectiveTrackpadBinding)
            return gestures.isEmpty ? nil : SystemGestureConflict(systemGesture: systemGesture, gestures: gestures)
        }
    }

    @MainActor
    static func openSettings() {
        guard let settingsURL else {
            return
        }
        NSWorkspace.shared.open(settingsURL)
    }
}

extension GestureSettings {
    fileprivate func hasEffectiveTrackpadBinding(_ gesture: TrackpadGesture) -> Bool {
        let gestureID = GestureID.trackpad(gesture)
        let isEffective = { (binding: GestureBinding) in
            binding.isEnabled && binding.action != .none && binding.action.isAllowed(for: gestureID)
        }
        if let binding = trackpadBindings.global[gesture], isEffective(binding) {
            return true
        }
        return trackpadBindings.applications.contains { application in
            application.bindings[gesture].map(isEffective) ?? false
        }
    }
}

extension SystemTrackpadGesture {
    fileprivate var preferenceKey: String {
        switch self {
        case .tapToClick:
            "Clicking"
        case .secondaryClick:
            "TrackpadRightClick"
        case .threeFingerTapLookUp:
            "TrackpadThreeFingerTapGesture"
        case .threeFingerDrag:
            "TrackpadThreeFingerDrag"
        case .threeFingerHorizontalSwipe:
            "TrackpadThreeFingerHorizSwipeGesture"
        case .threeFingerVerticalSwipe:
            "TrackpadThreeFingerVertSwipeGesture"
        case .fourFingerHorizontalSwipe:
            "TrackpadFourFingerHorizSwipeGesture"
        case .fourFingerVerticalSwipe:
            "TrackpadFourFingerVertSwipeGesture"
        case .fourFingerPinch:
            "TrackpadFourFingerPinchGesture"
        case .fiveFingerPinch:
            "TrackpadFiveFingerPinchGesture"
        case .twoFingerRightEdgeSwipe:
            "TrackpadTwoFingerFromRightEdgeSwipeGesture"
        case .twoFingerDoubleTapSmartZoom:
            "TrackpadTwoFingerDoubleTapGesture"
        }
    }

    fileprivate var isEnabledWhenUnset: Bool {
        switch self {
        case .tapToClick, .threeFingerTapLookUp, .threeFingerDrag:
            false
        case .secondaryClick, .threeFingerHorizontalSwipe, .threeFingerVerticalSwipe, .fourFingerHorizontalSwipe,
             .fourFingerVerticalSwipe, .fourFingerPinch, .fiveFingerPinch, .twoFingerRightEdgeSwipe,
             .twoFingerDoubleTapSmartZoom:
            true
        }
    }

    fileprivate var overlappingGestures: [TrackpadGesture] {
        switch self {
        case .threeFingerTapLookUp:
            [.threeFingerTap]
        case .threeFingerDrag:
            [
                .oneFixTwoSlideUp, .oneFixTwoSlideDown, .oneFixPressTwoSlideUp, .oneFixPressTwoSlideDown,
                .twoFixOneSlideUp, .twoFixOneSlideDown, .twoFixOneSlideLeft, .twoFixOneSlideRight,
                .threeFingerClick, .threeFingerPinchIn, .threeFingerPinchOut,
                .threeSwipeUp, .threeSwipeDown, .threeSwipeLeft, .threeSwipeRight,
            ]
        case .threeFingerHorizontalSwipe:
            [.threeSwipeLeft, .threeSwipeRight]
        case .threeFingerVerticalSwipe:
            [.threeSwipeUp, .threeSwipeDown]
        case .fourFingerHorizontalSwipe:
            [.fourSwipeLeft, .fourSwipeRight]
        case .fourFingerVerticalSwipe:
            [.fourSwipeUp, .fourSwipeDown]
        case .fourFingerPinch:
            [.threeSwipeDown, .fourSwipeDown]
        case .fiveFingerPinch:
            [.threeSwipeUp, .fourSwipeUp]
        case .twoFingerRightEdgeSwipe:
            [.rightSideScroll]
        case .tapToClick, .secondaryClick, .twoFingerDoubleTapSmartZoom:
            []
        }
    }
}
