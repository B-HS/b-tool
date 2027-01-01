import SwiftUI

struct PanelView: View {
    static let width: CGFloat = 340

    let closePanel: () -> Void
    @Environment(ToolHub.self) private var hub

    var body: some View {
        VStack(spacing: 0) {
            header
            Hairline()
            notices
            if hub.isEnabled(.sound) {
                SoundPanelSection()
            }
            ForEach(Tool.allCases.filter { $0 != .sound || !hub.isEnabled(.sound) }) { tool in
                PanelToolRow(tool: tool, closePanel: closePanel)
            }
        }
        .frame(width: Self.width)
        .background(.card)
    }

    private var header: some View {
        HStack(spacing: 0) {
            Text(verbatim: "b-tool")
                .text(.lead, .semibold)
                .foregroundStyle(.ink)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, Metric.side)
            BarButton("설정", symbol: "gearshape") { hub.openSettings(hub.route) }
            BarButton("b-tool 종료", symbol: "power") { NSApplication.shared.terminate(nil) }
        }
        .frame(height: Metric.header)
        .background(Tone.background)
    }

    @ViewBuilder
    private var notices: some View {
        if hub.needsAccessibility {
            Notice(.warning, "손쉬운 사용 권한이 필요합니다.") {
                Button("권한 열기") { hub.openSettings(.permissions) }.buttonStyle(.box())
            }
        }
        if !hub.legacy.running.isEmpty {
            Notice(.warning, "예전 앱이 함께 실행 중입니다.", detail: .verbatim(hub.legacy.running.map(\.name).joined(separator: ", "))) {
                Button("종료하기") { hub.legacy.quitAll() }.buttonStyle(.box())
            }
        }
    }
}
