import Foundation

struct ActionFailure: Error, Hashable {
    let message: String

    static var accessibilityPermissionMissing: ActionFailure {
        ActionFailure(message: String(localized: "손쉬운 사용 권한이 없어 제스처 동작을 실행하지 못했습니다.", table: "Core"))
    }

    static var systemCommandUnavailable: ActionFailure {
        ActionFailure(message: String(localized: "이 macOS 에서는 실행할 수 없는 시스템 기능입니다.", table: "Core"))
    }

    static func applicationNotFound(_ name: String) -> ActionFailure {
        ActionFailure(message: String(localized: "앱을 찾을 수 없습니다: \(name)", table: "Core"))
    }

    static func fileNotFound(_ name: String) -> ActionFailure {
        ActionFailure(message: String(localized: "파일을 찾을 수 없습니다: \(name)", table: "Core"))
    }

    static func fileNotOpened(_ name: String) -> ActionFailure {
        ActionFailure(message: String(localized: "파일을 열지 못했습니다: \(name)", table: "Core"))
    }

    static func websiteNotOpened(_ address: String) -> ActionFailure {
        ActionFailure(message: String(localized: "웹사이트를 열지 못했습니다: \(address)", table: "Core"))
    }

    static func scriptFailed(_ name: String, detail: String) -> ActionFailure {
        ActionFailure(message: String(localized: "스크립트를 실행하지 못했습니다: \(name) (\(detail))", table: "Core"))
    }
}
