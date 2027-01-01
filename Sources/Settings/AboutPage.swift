import AppKit
import SwiftUI

enum AppVersion {
    static let short = value("CFBundleShortVersionString")
    static let build = value("CFBundleVersion")

    private static func value(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "–"
    }
}

struct AboutPage: View {
    private static let repository = URL(string: "https://github.com/B-HS/b-tool")
    private static let iconSize: CGFloat = 72
    private static let credits = [
        ("libASPL", "MIT"), ("Pretendard", "OFL 1.1"), ("JetBrains Mono", "OFL 1.1"),
    ]

    @Environment(\.openURL) private var openURL

    var body: some View {
        PageScroll {
            HStack(spacing: 16) {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .frame(width: Self.iconSize, height: Self.iconSize)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: "b-tool").text(.title, .semibold).foregroundStyle(.ink)
                    Text("매일 쓰는 macOS 도구를 하나로 모았습니다.").text(.label).foregroundStyle(.mutedInk)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Metric.side)
            .padding(.vertical, 20)
            .background(.card)
            Hairline()
            SettingsSection("이 앱") {
                row("버전", AppVersion.short)
                row("빌드", AppVersion.build)
                SettingsRow("소스와 릴리스") {
                    Button("GitHub 열기") { Self.repository.map { openURL($0) } }.buttonStyle(.box())
                }
            }
            SettingsSection("함께 쓴 것", count: Self.credits.count) {
                ForEach(Self.credits, id: \.0) { row(.verbatim($0.0), $0.1) }
            }
        }
    }

    private func row(_ title: LocalizedStringResource, _ value: String) -> some View {
        SettingsRow(title) {
            Text(verbatim: value).text(.label, .regular, .mono).foregroundStyle(.mutedInk).textSelection(.enabled)
        }
    }
}
