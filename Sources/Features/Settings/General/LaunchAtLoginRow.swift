import SwiftUI

struct LaunchAtLoginRow: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let launchAtLogin = model.launchAtLogin
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: Binding {
                launchAtLogin.state.isOn
            } set: { isOn in
                launchAtLogin.setEnabled(isOn)
            }) {
                Text("로그인 시 실행")
                Text(verbatim: launchAtLogin.state.localizedTitle)
            }
            if let message = launchAtLogin.lastErrorMessage {
                Text(verbatim: message)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Button("다시 확인") {
                    launchAtLogin.refresh()
                }
                if launchAtLogin.state == .requiresApproval {
                    Button("시스템 설정에서 승인") {
                        launchAtLogin.openSystemSettings()
                    }
                }
            }
            .controlSize(.small)
        }
    }
}
