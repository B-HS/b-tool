import GestureCore
import SwiftUI

struct ActionPicker: View {
    let title: String
    let options: ActionPickerOptions
    let current: ActionChoice
    let onSelect: @MainActor (ActionChoice) -> Void

    var body: some View {
        Picker(selection: Binding(get: { current }, set: { onSelect($0) })) {
            if options.offersAllApplicationsSetting {
                Text("모든 앱 설정 사용").tag(ActionChoice.allApplicationsSetting)
            }
            Text(verbatim: GestureAction.none.localizedTitle).tag(ActionChoice.doNothing)
            if case .custom(let action) = current {
                Text(verbatim: action.localizedTitle).tag(current)
            }
            ForEach(options.sections(keeping: current)) { section in
                Section(section.category.localizedTitle) {
                    ForEach(section.actions, id: \.self) { action in
                        Text(verbatim: action.localizedTitle).tag(ActionChoice.builtIn(action))
                    }
                }
            }
            if options.offersCustomActions {
                Section {
                    ForEach(CustomActionKind.allCases, id: \.self) { kind in
                        Text(verbatim: kind.localizedMenuTitle).tag(ActionChoice.requestCustom(kind))
                    }
                }
            }
        } label: {
            Text(verbatim: title)
        }
        .labelsHidden()
    }
}

extension CustomActionKind {
    var localizedMenuTitle: String {
        switch self {
        case .keyboardShortcut:
            String(localized: "키보드 단축키…")
        case .launchApplication:
            String(localized: "앱 실행…")
        case .openFile:
            String(localized: "파일 열기…")
        case .openWebsite:
            String(localized: "웹사이트 열기…")
        }
    }
}
