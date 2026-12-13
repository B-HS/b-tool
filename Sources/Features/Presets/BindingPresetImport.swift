import GestureCore

struct BindingPresetImport: Hashable {
    let preset: GestureBindingPreset
    let droppedEntryCount: Int

    var trackpadAssignmentCount: Int {
        preset.trackpadBindings.allBindings.count
    }

    var characterAssignmentCount: Int {
        preset.characterBindings.allBindings.count
    }

    var applicationEntryCount: Int {
        preset.trackpadBindings.applications.count + preset.characterBindings.applications.count
    }

    var customActionCount: Int {
        (preset.trackpadBindings.allBindings + preset.characterBindings.allBindings).count { $0.action.isCustom }
    }

    var confirmationMessage: String {
        var paragraphs = [
            String(localized: "트랙패드와 문자 제스처에 지금 지정한 동작이 모두 이 프리셋의 내용으로 바뀝니다. 다른 설정은 그대로입니다."),
            String(localized: "트랙패드 지정 \(trackpadAssignmentCount)개 · 문자 지정 \(characterAssignmentCount)개 · 앱별 항목 \(applicationEntryCount)개"),
        ]
        if droppedEntryCount > 0 {
            paragraphs.append(String(localized: "이 버전에서 알 수 없는 항목 \(droppedEntryCount)개는 가져오지 않습니다."))
        }
        if customActionCount > 0 {
            paragraphs.append(String(localized: "키보드 단축키, 앱 실행, 파일 열기, 웹사이트 열기 동작이 \(customActionCount)개 들어 있습니다. 파일 열기는 스크립트도 실행할 수 있으니 믿을 수 있는 곳에서 받은 프리셋만 가져오세요."))
        }
        return paragraphs.joined(separator: "\n\n")
    }
}

extension GestureAction {
    var isCustom: Bool {
        switch self {
        case .none, .builtIn:
            false
        case .keyboardShortcut, .launchApplication, .openFile, .openURL:
            true
        }
    }
}
