import AppKit
import SwiftUI

struct AboutSettingsView: View {
    private static let iconSize: CGFloat = 96
    private static let shortVersionKey = "CFBundleShortVersionString"
    private static let buildVersionKey = "CFBundleVersion"

    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: Self.iconSize, height: Self.iconSize)
            Text(verbatim: "FourGesture")
                .font(.title.weight(.semibold))
            Text("버전 \(Self.infoValue(Self.shortVersionKey)) (\(Self.infoValue(Self.buildVersionKey)))")
                .foregroundStyle(.secondary)
            Text("트랙패드 제스처로 탭, 창, 앱을 다루는 메뉴 막대 앱")
                .font(.callout)
                .foregroundStyle(.tertiary)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private static func infoValue(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? "-"
    }
}

#Preview {
    AboutSettingsView()
        .frame(width: SettingsTab.contentSize.width, height: SettingsTab.contentSize.height)
}
