import SwiftUI

struct PermissionsPage: View {
    @Environment(ToolHub.self) private var hub

    var body: some View {
        PageScroll {
            SettingsSection("필요한 권한") {
                permission(
                    "손쉬운 사용",
                    hint: "제스처, 창 전환, 창 배치에 필요합니다. AI 사용량 패널을 Dock 에 정확히 붙일 때도 씁니다.",
                    isGranted: hub.permission.state == .granted
                ) {
                    Button("허용하기") { hub.permission.requestAccess() }.buttonStyle(.box(.strong))
                }
                if hub.permission.state == .notGranted, hub.permission.hasRequestedAccess {
                    SettingsRow(
                        "시스템 설정에서 켰는데도 그대로인가요?",
                        hint: "켜 둔 기록이 지금 b-tool 과 맞지 않을 때 생깁니다. 기록을 지우고 다시 요청하니, 열리는 설정에서 b-tool 을 한 번 더 켜세요."
                    ) {
                        Button("다시 등록") { hub.permission.registerAgain() }.buttonStyle(.box())
                    }
                }
            }
            SettingsSection("쓰는 기능에 따라") {
                permission(
                    "화면 기록",
                    hint: "창 전환에서 창 미리보기를 보여 줄 때만 씁니다. 없으면 앱 아이콘이 나옵니다.",
                    isGranted: hub.privacy.hasScreenRecording
                ) {
                    Button("허용하기") { hub.privacy.requestScreenRecording() }.buttonStyle(.box())
                }
                permission(
                    "마이크",
                    hint: "앱별 볼륨이 가상 오디오 장치의 소리를 읽을 때만 씁니다. 실제 마이크는 듣지 않습니다.",
                    isGranted: hub.privacy.microphoneStatus == .authorized
                ) {
                    Button("허용하기") { hub.privacy.requestMicrophone() }.buttonStyle(.box())
                }
                SettingsRow("입력 모니터링", hint: "트랙패드를 만져도 손가락 수가 바뀌지 않을 때만 확인하세요.") {
                    Button("설정 열기") { hub.privacy.openInputMonitoring() }.buttonStyle(.box())
                }
            }
            SettingsFootnote("손쉬운 사용 권한을 끌 때는 b-tool 을 먼저 종료하세요. 실행 중에 끄면 키보드와 마우스 입력이 잠시 멈출 수 있습니다.")
        }
        .onAppear {
            hub.permission.refresh()
            hub.privacy.refresh()
        }
    }

    private func permission(
        _ title: LocalizedStringResource,
        hint: LocalizedStringResource,
        isGranted: Bool,
        @ViewBuilder actions: @escaping () -> some View
    ) -> some View {
        SettingsRow(title, hint: hint) {
            HStack(spacing: Metric.gap) {
                StatusText(isGranted ? .success : .warning, isGranted ? "허용됨" : "허용 안 됨")
                if !isGranted {
                    actions()
                }
            }
        }
    }
}
