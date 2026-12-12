import SwiftUI

struct SettingsView: View {
    private static let windowSize = CGSize(width: 560, height: 440)
    private static let placeholderSymbolName = "hand.tap"

    var body: some View {
        ContentUnavailableView("설정", systemImage: Self.placeholderSymbolName)
            .frame(width: Self.windowSize.width, height: Self.windowSize.height)
    }
}
