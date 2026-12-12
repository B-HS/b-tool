import GestureCore
import SwiftUI

struct GeneralSettingsView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Toggle("FourGesture 사용", isOn: $model.settings.isEnabled)
                Toggle("트랙패드 제스처 사용", isOn: $model.settings.isTrackpadEnabled)
                    .disabled(!model.settings.isEnabled)
            }
            Section("시작과 표시") {
                LaunchAtLoginRow()
                Toggle(isOn: $model.settings.preferences.showsMenuBarIcon) {
                    Text("메뉴 막대에 아이콘 보기")
                    Text("아이콘을 숨긴 뒤에는 FourGesture 를 다시 실행하면 설정 창이 열립니다.")
                }
            }
            AccessibilityPermissionSection()
            TrackpadStatusSection()
            SystemGestureConflictSection()
            Section("진단") {
                Picker("로그 수준", selection: $model.settings.preferences.logLevel) {
                    ForEach(LogLevel.allCases, id: \.self) { level in
                        Text(verbatim: level.localizedTitle).tag(level)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

extension LogLevel {
    var localizedTitle: String {
        switch self {
        case .quiet:
            String(localized: "오류만")
        case .standard:
            String(localized: "기본")
        case .info:
            String(localized: "자세히")
        case .debug:
            String(localized: "디버그")
        }
    }
}

#Preview {
    GeneralSettingsView()
        .environment(PreviewAppServices.sample.makeLaunchedModel())
        .frame(width: SettingsTab.contentSize.width, height: SettingsTab.contentSize.height)
}
