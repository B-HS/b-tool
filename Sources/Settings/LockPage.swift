import SwiftUI

struct LockPage: View {
    private static let fieldWidth: CGFloat = 220

    let tool: LockTool
    @State private var password = ""
    @State private var confirmation = ""
    @State private var hasFailedToSave = false
    @State private var isConfirmingClear = false

    var body: some View {
        PageScroll {
            failureNotice
            SettingsSection("암호") {
                SettingsRow(
                    "상태",
                    hint: "Mac 로그인 암호와 따로 씁니다. 암호 자체는 저장하지 않고 확인에 쓸 값만 키체인에 둡니다."
                ) {
                    HStack(spacing: Metric.gap) {
                        StatusText(tool.hasPassword ? .success : .warning, tool.hasPassword ? "정해짐" : "아직 없음")
                        if tool.hasPassword {
                            Button("지우기…") { isConfirmingClear = true }.buttonStyle(.box(.destructive))
                        }
                    }
                }
                SettingsRow(tool.hasPassword ? "새 암호" : "암호") {
                    TextBox("새 암호", text: $password, isSecret: true).frame(width: Self.fieldWidth)
                }
                SettingsRow("한 번 더") {
                    TextBox("한 번 더", text: $confirmation, isSecret: true, hasError: hasMismatch, onSubmit: save)
                        .frame(width: Self.fieldWidth)
                }
                SettingsRow(saveHint) {
                    Button(tool.hasPassword ? "암호 바꾸기" : "암호 정하기", action: save)
                        .buttonStyle(.box(.strong))
                        .disabled(!canSave)
                }
            }
            SettingsSection("단축키") {
                SettingsRow("화면 잠그기") {
                    HStack(spacing: Metric.gap) {
                        Button("지금 잠그기") { tool.lock() }
                            .buttonStyle(.box(.ghost))
                            .disabled(!tool.hasPassword || !tool.isRunning)
                        ShortcutField(
                            label: "화면 잠그기",
                            text: tool.shortcut.displayString,
                            failure: tool.shortcutFailure,
                            requiresModifier: true,
                            onRecord: tool.setShortcut
                        )
                    }
                }
                SettingsRow(
                    "비상 해제",
                    hint: "암호를 잊었을 때 암호 없이 푸는 단축키입니다. 키를 아는 사람은 누구나 풀 수 있으니 필요할 때만 정하세요."
                ) {
                    ShortcutField(
                        label: "비상 해제",
                        text: tool.emergencyShortcut?.displayString,
                        failure: tool.emergencyShortcutFailure,
                        requiresModifier: true,
                        onClear: { tool.setEmergencyShortcut(nil) },
                        onRecord: { tool.setEmergencyShortcut($0) }
                    )
                }
            }
            SettingsFootnote("잠근 동안에는 Mac 이 잠들지 않아 빌드와 다운로드가 계속됩니다. 제스처, 창 전환, 다른 단축키는 멈춥니다. macOS 의 잠금 화면만큼 안전하지는 않습니다. 암호를 잊고 비상 해제도 없으면 전원 버튼을 길게 눌러 Mac 을 다시 켜야 합니다.")
        }
        .alert("잠금 암호를 지울까요?", isPresented: $isConfirmingClear) {
            Button("지우기", role: .destructive, action: tool.clearPassword)
            Button("취소", role: .cancel) {}
        } message: {
            Text("새 암호를 정하기 전까지 화면을 잠글 수 없습니다.")
        }
    }

    @ViewBuilder
    private var failureNotice: some View {
        if hasFailedToSave {
            Notice(.failure, "암호를 키체인에 저장하지 못했습니다.")
        }
        switch tool.failure {
        case .noPassword where !tool.hasPassword:
            Notice(.warning, "암호를 먼저 정해야 잠글 수 있습니다.")
        case .paused:
            Notice(.warning, "안전 모드로 열려 잠글 수 없습니다.", detail: "b-tool 을 다시 열면 잠글 수 있습니다.")
        case .system:
            Notice(.failure, "화면을 잠그지 못했습니다.", detail: "비상 해제 단축키를 다른 앱이 쓰고 있는지 확인하세요.")
        default:
            EmptyView()
        }
    }

    private var hasMismatch: Bool {
        !confirmation.isEmpty && !password.hasPrefix(confirmation) && password != confirmation
    }

    private var saveHint: LocalizedStringResource {
        if hasMismatch {
            return "두 암호가 다릅니다."
        }
        return canSave ? "두 암호가 같습니다." : "같은 암호를 두 번 적으세요."
    }

    private var canSave: Bool {
        !password.isEmpty && password == confirmation
    }

    private func save() {
        guard canSave else {
            return
        }
        hasFailedToSave = !tool.setPassword(password)
        password = ""
        confirmation = ""
    }
}
