import DisplayKit
import SwiftUI

struct DisplayPage: View {
    let tool: DisplayTool

    var body: some View {
        PageScroll {
            if let message = tool.errorMessage {
                Notice(.failure, "화면을 돌리지 못했습니다.", detail: .verbatim(message)) {
                    IconButton("닫기", symbol: "xmark", action: tool.clearError)
                }
            }
            SettingsSection("연결된 디스플레이", count: tool.displays.count) {
                if tool.displays.isEmpty {
                    EmptyState(
                        symbol: "display",
                        tool.isRunning ? "연결된 디스플레이가 없습니다." : "화면 회전이 꺼져 있습니다.",
                        detail: tool.isRunning ? "연결하면 여기에 나타납니다." : "위의 스위치를 켜면 디스플레이를 불러옵니다."
                    )
                    Hairline()
                }
                ForEach(tool.displays) { DisplayRotationRow(display: $0) }
            }
            SettingsSection("시스템") {
                SettingsRow("해상도와 배열", hint: "macOS 의 디스플레이 설정에서 바꿉니다.") {
                    Button("디스플레이 설정 열기", action: tool.openDisplaySettings).buttonStyle(.box())
                }
            }
            SettingsFootnote("돌린 뒤 10초 안에 유지를 누르지 않으면 이전 방향으로 돌아갑니다. 일부 어댑터와 화면 미러링에서는 돌아가지 않을 수 있습니다.")
        }
        .onAppear(perform: tool.refresh)
    }
}

struct DisplayRotationRow: View {
    let display: DisplayInfo
    var isCompact = false
    @Environment(ToolHub.self) private var hub

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Metric.gap) {
                if isCompact {
                    Text(verbatim: display.name).text(.note).foregroundStyle(.mutedInk).lineLimit(1)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    SettingsWords(title: .verbatim(display.name), hint: display.kind)
                }
                if hub.display.busyDisplay == display.id {
                    ProgressView().controlSize(.small)
                }
                Segments("방향", selection: Binding {
                    display.rotation
                } set: { angle in
                    hub.display.rotate(display, to: angle)
                }, choices: RotationAngle.allCases.map { Choice($0, .verbatim("\($0.rawValue)°")) })
                .fixedSize()
                .disabled(hub.display.busyDisplay != nil)
            }
            .padding(.leading, isCompact ? Metric.side + 30 : Metric.side)
            .padding(.trailing, Metric.side)
            .frame(minHeight: Metric.subBar - Metric.line)
            .padding(.vertical, isCompact ? 0 : 4)
            Hairline()
        }
        .background(.card)
    }
}

private extension DisplayInfo {
    var kind: LocalizedStringResource {
        isBuiltIn ? "내장" : "외장"
    }
}
