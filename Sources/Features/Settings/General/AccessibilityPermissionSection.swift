import SwiftUI

struct AccessibilityPermissionSection: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let permission = model.permission
        let isGranted = permission.state == .granted
        Section("손쉬운 사용 권한") {
            LabeledContent {
                Label {
                    Text(isGranted ? "허용됨" : "허용 안 됨")
                } icon: {
                    Image(systemName: isGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(isGranted ? .green : .orange)
                }
            } label: {
                Text("손쉬운 사용")
                Text("클릭 제스처, 키 입력, 창 조작에 필요합니다.")
            }
            HStack {
                if !isGranted {
                    Button("권한 요청…") {
                        permission.requestAccess()
                    }
                }
                Button("시스템 설정 열기") {
                    permission.openSystemSettings()
                }
                Button("다시 확인") {
                    permission.refresh()
                }
            }
            LabeledContent("클릭·스크롤 처리") {
                Text(model.runtime.status.isEventTapActive ? "켜짐" : "꺼짐")
            }
            Text("권한을 끄기 전에 FourGesture 를 먼저 종료하세요. 실행 중에 권한을 끄면 키보드와 마우스 입력이 잠시 멈출 수 있습니다.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
