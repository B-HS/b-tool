import SwiftUI

struct ArrangePage: View {
    let tool: ArrangeTool
    @Environment(ToolHub.self) private var hub

    var body: some View {
        PageScroll {
            if hub.permission.state == .notGranted {
                Notice(.warning, "손쉬운 사용 권한이 있어야 다른 앱의 창을 옮길 수 있습니다.") {
                    Button("권한 열기") { hub.route = .permissions }.buttonStyle(.box())
                }
            }
            if let app = tool.similarRunningApp {
                Notice(.warning, "\(app) 도 실행 중입니다.", detail: "같은 단축키를 쓰면 창이 두 번 움직입니다. 한쪽만 켜 두세요.")
            }
            ForEach(WindowArrangement.Group.allCases) { group in
                SettingsSection(group.title) {
                    ForEach(group.arrangements) { row($0) }
                }
            }
            SettingsSection("초기화") {
                SettingsRow("단축키를 처음 값으로", hint: "같은 동작을 트랙패드 제스처에도 지정할 수 있습니다.") {
                    Button("기본값 복원") { tool.restoreDefaultShortcuts() }
                        .buttonStyle(.box())
                        .disabled(!tool.hasChanges)
                }
            }
        }
    }

    private func row(_ arrangement: WindowArrangement) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                ArrangementIcon(arrangement: arrangement)
                Text(arrangement.title).text(.label, .medium).foregroundStyle(.ink)
                Spacer(minLength: 0)
                ShortcutField(
                    label: arrangement.title,
                    text: tool.shortcut(for: arrangement)?.displayString,
                    failure: tool.failure(for: arrangement),
                    onClear: { tool.setShortcut(nil, for: arrangement) },
                    onRecord: { tool.setShortcut($0, for: arrangement) }
                )
            }
            .padding(.horizontal, Metric.side)
            .frame(height: Metric.subBar - Metric.line)
            Hairline()
        }
        .background(.card)
    }
}

struct ArrangementIcon: View {
    private static let size = CGSize(width: 26, height: 18)
    private static let floatingFrame = CGRect(x: 7, y: 5, width: 12, height: 8)

    let arrangement: WindowArrangement

    var body: some View {
        ZStack(alignment: .topLeading) {
            Rectangle().strokeBorder(.border)
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.ink)
                    .frame(width: Self.size.width, height: Self.size.height)
            } else {
                Rectangle()
                    .fill(.ink)
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .accessibilityHidden(true)
    }

    private var symbol: String? {
        switch arrangement {
        case .larger: "plus"
        case .smaller: "minus"
        case .restore: "arrow.uturn.backward"
        case .nextDisplay: "chevron.right.2"
        case .previousDisplay: "chevron.left.2"
        default: nil
        }
    }

    private var frame: CGRect {
        let screen = CGRect(origin: .zero, size: Self.size).insetBy(dx: 2, dy: 2)
        return arrangement.placement.map {
            WindowPlacementGeometry.frame(for: $0, in: screen, current: Self.floatingFrame)
        } ?? screen
    }
}
