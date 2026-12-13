import Foundation
import GestureCore

enum BindingPresetFailure: LocalizedError, Hashable {
    case unreadable
    case tooLarge
    case notAPreset
    case newerFormatVersion
    case exportFailed(reason: String)

    init(_ error: GestureBindingPresetError) {
        switch error {
        case .notAPreset:
            self = .notAPreset
        case .newerFormatVersion:
            self = .newerFormatVersion
        }
    }

    var errorDescription: String? {
        guard case .exportFailed = self else {
            return String(localized: "프리셋을 가져오지 못했습니다")
        }
        return String(localized: "프리셋을 내보내지 못했습니다")
    }

    var failureReason: String? {
        switch self {
        case .unreadable:
            String(localized: "파일을 읽을 수 없습니다.")
        case .tooLarge:
            String(localized: "파일이 너무 커서 프리셋으로 읽지 않았습니다.")
        case .notAPreset:
            String(localized: "FourGesture 프리셋 파일이 아닙니다.")
        case .newerFormatVersion:
            String(localized: "더 새로운 버전의 FourGesture 에서 만든 프리셋입니다. FourGesture 를 업데이트한 뒤 다시 가져오세요.")
        case .exportFailed(let reason):
            reason
        }
    }
}
