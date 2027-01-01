import AppKit
import SwiftUI

struct CornersPage: View {
    private static let previewHeight: CGFloat = 148
    private static let previewWindow = CGSize(width: 260, height: 180)
    private static let defaultPreviewRadius = 16.0

    let tool: CornersTool

    var body: some View {
        PageScroll {
            if !tool.isSupported {
                Notice(.warning, "macOS 26.4 부터 쓸 수 있습니다.", detail: "이 버전에서는 시스템 설정을 바꾸지 않습니다.")
            }
            if tool.didFailToWrite {
                Notice(.failure, "설정을 저장하지 못했습니다.")
            }
            if tool.state == .partial {
                Notice(
                    .warning,
                    "일부 창에만 적용되어 있습니다.",
                    detail: "일반 창과 보조 패널의 값이 다릅니다. 아래에서 다시 고르면 둘 다 맞춥니다."
                )
            }
            preview
            SettingsSection("모서리") {
                SettingsRow("지금 시스템 설정", hint: "b-tool 이 따로 기억하지 않고 macOS 설정을 그대로 읽습니다.") {
                    Text(tool.state.label).text(.label, .medium).foregroundStyle(.ink)
                }
                SettingsRow("모양", hint: "숫자가 클수록 둥급니다. 모든 앱 창에 적용됩니다.") {
                    Segments("모양", selection: selection, choices: choices).fixedSize()
                }
                .disabled(!tool.isSupported)
            }
            SettingsSection("열려 있는 앱", count: tool.runningApps.count) {
                SettingsRow(
                    "다시 연 앱부터 바뀝니다.",
                    hint: "고른 앱을 정상 종료한 뒤 다시 엽니다. 저장하지 않은 작업이 있으면 그 앱이 먼저 묻습니다."
                ) {
                    Button("고른 앱 다시 열기") { tool.relaunchSelectedApps() }
                        .buttonStyle(.box())
                        .disabled(tool.selectedApps.isEmpty || tool.isRelaunching)
                }
                ForEach(tool.runningApps) { appRow($0) }
            }
            SettingsFootnote("b-tool 을 끄거나 지워도 이 설정은 남습니다. 지우기 전에 기본값으로 되돌리세요. macOS 의 비공개 설정이라 업데이트 뒤 동작하지 않을 수 있고, 창을 직접 그리는 앱에는 적용되지 않을 수 있습니다.")
        }
        .onAppear(perform: tool.refresh)
    }

    private var choices: [Choice<Double?>] {
        let fixed: [Choice<Double?>] = [Choice(nil, "기본값"), Choice(.some(WindowCornerSetting.squareRadius), "직각")]
        return fixed + CornersTool.radiusChoices.map { Choice(.some($0), .verbatim($0.formatted())) }
    }

    private var selection: Binding<Double?> {
        Binding {
            switch tool.state {
            case .systemDefault: nil
            case .uniform(let radius): radius
            case .partial: -1
            }
        } set: { radius in
            if let radius {
                tool.apply(radius: radius)
            } else {
                tool.restoreDefault()
            }
        }
    }

    private var preview: some View {
        let radius = switch tool.state {
        case .uniform(let radius): radius
        case .systemDefault, .partial: Self.defaultPreviewRadius
        }
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return VStack(spacing: 0) {
            ZStack(alignment: .top) {
                Tone.sidebar.color
                shape
                    .fill(.card)
                    .overlay { shape.strokeBorder(.border) }
                    .overlay(alignment: .topLeading) {
                        HStack(spacing: 6) {
                            ForEach(0..<3, id: \.self) { _ in Circle().fill(.mutedInk.faded(0.5)).frame(width: 9, height: 9) }
                        }
                        .padding(12)
                    }
                    .frame(width: Self.previewWindow.width, height: Self.previewWindow.height)
                    .padding(.top, 28)
                    .animation(.easeOut(duration: 0.16), value: radius)
            }
            .frame(height: Self.previewHeight, alignment: .top)
            .clipped()
            Hairline()
        }
        .accessibilityHidden(true)
    }

    private func appRow(_ app: CornersTool.RunningApp) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: Metric.gap) {
                Toggle(isOn: Binding {
                    tool.selectedApps.contains(app.id)
                } set: { isSelected in
                    if isSelected {
                        tool.selectedApps.insert(app.id)
                    } else {
                        tool.selectedApps.remove(app.id)
                    }
                }) {
                    HStack(spacing: Metric.gap) {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: app.bundleURL.path)).resizable().frame(width: 18, height: 18)
                        Text(verbatim: app.name)
                    }
                }
                .toggleStyle(.boxCheck)
                .disabled(tool.isRelaunching)
                Spacer(minLength: 0)
                if let progress = tool.progress[app.bundleURL] {
                    StatusText(progress.kind, progress.label)
                }
            }
            .padding(.horizontal, Metric.side)
            .frame(height: Metric.listRow - Metric.line)
            Hairline()
        }
        .background(.card)
    }
}

extension WindowCornerSetting.State {
    var label: LocalizedStringResource {
        switch self {
        case .systemDefault: "기본값"
        case .uniform(let radius) where radius <= WindowCornerSetting.squareRadius: "직각"
        case .uniform(let radius): "반경 \(radius.formatted())"
        case .partial: "일부만 적용됨"
        }
    }
}

private extension CornersTool.RelaunchProgress {
    var kind: NoticeKind {
        switch self {
        case .waiting: .info
        case .done: .success
        case .stillOpen: .warning
        case .failed: .failure
        }
    }

    var label: LocalizedStringResource {
        switch self {
        case .waiting: "종료를 기다리는 중"
        case .done: "다시 열었습니다"
        case .stillOpen: "종료되지 않아 그대로 두었습니다"
        case .failed: "다시 열지 못했습니다"
        }
    }
}
