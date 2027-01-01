import SwiftUI

struct GeneralPage: View {
    @Environment(ToolHub.self) private var hub
    @State private var language = InterfaceLanguage.current

    var body: some View {
        @Bindable var preferences = hub.preferences
        PageScroll {
            if !hub.legacy.running.isEmpty {
                Notice(
                    .warning,
                    "예전 앱이 함께 실행 중이라 단축키와 제스처가 두 번 동작할 수 있습니다.",
                    detail: "\(hub.legacy.running.map(\.name).joined(separator: ", ")) · 로그인 항목에서도 빼 두면 다시 켜지지 않습니다."
                ) {
                    Button("로그인 항목") { hub.launchAtLogin.openSystemSettings() }.buttonStyle(.box(.ghost))
                    Button("모두 종료") { hub.legacy.quitAll() }.buttonStyle(.box())
                }
            }
            SettingsSection("시작") {
                SettingsToggle(
                    "로그인할 때 열기",
                    hint: .verbatim(hub.launchAtLogin.state.localizedTitle),
                    isOn: Binding { hub.launchAtLogin.state.isOn } set: { hub.launchAtLogin.setEnabled($0) }
                )
                if hub.launchAtLogin.state == .requiresApproval {
                    Notice(.warning, "시스템 설정에서 승인해야 합니다.") {
                        Button("로그인 항목 열기") { hub.launchAtLogin.openSystemSettings() }.buttonStyle(.box())
                    }
                }
                if let message = hub.launchAtLogin.lastErrorMessage {
                    Notice(.failure, .verbatim(message))
                }
            }
            SettingsSection("메뉴 막대") {
                SettingsToggle(
                    "메뉴 막대에 아이콘 보기",
                    hint: "숨긴 뒤에는 b-tool 을 다시 실행하면 이 창이 열립니다.",
                    isOn: $preferences.showsMenuBarIcon
                )
                SettingsRow("보이는 것", hint: "볼륨은 소리 도구가 켜져 있을 때 보입니다.") {
                    Segments("보이는 것", selection: $preferences.menuBarFace, choices: [
                        Choice(.app, "b-tool"), Choice(.volumeSymbol, "볼륨 그림"), Choice(.volumePercent, "볼륨 숫자"),
                    ])
                    .fixedSize()
                }
                .disabled(!preferences.showsMenuBarIcon)
            }
            SettingsSection("언어") {
                SettingsRow("화면 언어", hint: "바꾼 언어는 b-tool 을 다시 열면 보입니다.") {
                    HStack(spacing: Metric.gap) {
                        if language != InterfaceLanguage.atLaunch {
                            Button("다시 열기", action: AppRelaunch.relaunch).buttonStyle(.box(.strong))
                        }
                        SelectBox("화면 언어", selection: $language, choices: InterfaceLanguage.allCases.map { Choice($0, $0.label) })
                    }
                }
            }
        }
        .onChange(of: language) { language.apply() }
    }
}
