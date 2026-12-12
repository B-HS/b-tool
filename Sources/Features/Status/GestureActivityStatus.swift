import Foundation
import GestureCore

enum GestureActivityStatus: Equatable {
    case turnedOff
    case multitouchUnavailable
    case noTrackpad
    case accessibilityRequired
    case framesNotReceived
    case trackpadGesturesOff
    case active

    init(
        settings: GestureSettings,
        runtimeStatus: GestureRuntimeStatus,
        permissionState: AccessibilityPermissionState
    ) {
        if !settings.isEnabled {
            self = .turnedOff
            return
        }
        switch runtimeStatus.availability {
        case .frameworkUnavailable:
            self = .multitouchUnavailable
        case .noTrackpad:
            self = .noTrackpad
        case _ where permissionState == .notGranted:
            self = .accessibilityRequired
        case .framesNotReceived:
            self = .framesNotReceived
        case _ where !settings.isTrackpadEnabled:
            self = .trackpadGesturesOff
        default:
            self = .active
        }
    }

    var localizedTitle: String {
        switch self {
        case .turnedOff:
            String(localized: "FourGesture 꺼짐")
        case .multitouchUnavailable:
            String(localized: "이 버전의 macOS 에서 트랙패드 입력을 읽을 수 없음")
        case .noTrackpad:
            String(localized: "트랙패드를 찾지 못함")
        case .accessibilityRequired:
            String(localized: "손쉬운 사용 권한 필요")
        case .framesNotReceived:
            String(localized: "트랙패드 입력이 들어오지 않음")
        case .trackpadGesturesOff:
            String(localized: "트랙패드 제스처 꺼짐")
        case .active:
            String(localized: "FourGesture 켜짐")
        }
    }

    var menuBarSymbolName: String {
        switch self {
        case .active:
            "hand.tap"
        case .turnedOff, .trackpadGesturesOff:
            "hand.raised.slash"
        case .multitouchUnavailable, .noTrackpad, .accessibilityRequired, .framesNotReceived:
            "exclamationmark.triangle"
        }
    }
}
