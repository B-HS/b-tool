import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct CursorPage: View {
    private static let previewHeight: CGFloat = 168
    private static let previewScale = 0.35

    let tool: CursorTool
    @State private var isChoosingImage = false

    var body: some View {
        @Bindable var settings = tool.settings
        PageScroll {
            preview
            SettingsSection("단축키") {
                SettingsRow("누르고 있는 동안 보기", hint: "키를 떼면 사라집니다.") {
                    HStack(spacing: Metric.gap) {
                        Button("2초 동안 보기", action: tool.preview).buttonStyle(.box(.ghost)).disabled(!tool.isRunning)
                        ShortcutField(
                            label: "누르고 있는 동안 보기",
                            text: settings.shortcut.displayString,
                            failure: tool.shortcutFailure,
                            onRecord: tool.setShortcut
                        )
                    }
                }
            }
            SettingsSection("모양") {
                SettingsSlider(
                    "밝은 원의 반지름",
                    value: $settings.radius,
                    in: CursorSettings.radiusRange,
                    step: 1,
                    valueText: settings.radius.formatted(.number.precision(.fractionLength(0)))
                )
                SettingsSlider(
                    "어두운 정도",
                    value: $settings.opacity,
                    in: CursorSettings.opacityRange,
                    valueText: settings.opacity.formatted(.percent.precision(.fractionLength(0)))
                )
                SettingsRow("덮는 색") {
                    ColorPicker(selection: Binding {
                        Color(nsColor: settings.color)
                    } set: {
                        settings.color = NSColor($0)
                    }) { Text("덮는 색") }
                    .labelsHidden()
                }
                SettingsToggle("색 대신 그림으로 덮기", isOn: $settings.usesPattern)
                if settings.usesPattern {
                    SettingsRow(
                        "그림",
                        hint: settings.patternPath.map { .verbatim(URL(filePath: $0).lastPathComponent) } ?? "고른 그림이 없어 색으로 덮습니다."
                    ) {
                        Button("그림 고르기…") { isChoosingImage = true }.buttonStyle(.box())
                    }
                }
            }
            SettingsSection("범위") {
                SettingsToggle(
                    "모든 화면 덮기",
                    hint: "끄면 커서가 있는 화면만 어두워집니다.",
                    isOn: $settings.coversAllScreens
                )
            }
        }
        .fileImporter(isPresented: $isChoosingImage, allowedContentTypes: [.image]) { result in
            if case .success(let url) = result {
                settings.patternPath = url.path(percentEncoded: false)
            }
        }
    }

    private var preview: some View {
        let settings = tool.settings
        let diameter = settings.radius * 2 * Self.previewScale
        return VStack(spacing: 0) {
            ZStack {
                Tone.background.color
                Image(systemName: "cursorarrow").font(.system(size: 18)).foregroundStyle(.ink)
                Group {
                    if let pattern = settings.pattern {
                        Image(nsImage: pattern).resizable().scaledToFill()
                    } else {
                        Color(nsColor: settings.color)
                    }
                }
                .opacity(settings.opacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .mask {
                    Rectangle().overlay { Circle().frame(width: diameter, height: diameter).blendMode(.destinationOut) }
                        .compositingGroup()
                }
            }
            .frame(height: Self.previewHeight)
            .clipped()
            Hairline()
        }
        .accessibilityHidden(true)
    }
}
