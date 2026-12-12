import AppKit
import SwiftUI

struct MenuBarMenu: View {
    static let symbolName = "hand.tap"

    var body: some View {
        SettingsLink {
            Text("설정 열기…")
        }
        .keyboardShortcut(",")
        Divider()
        Button("FourGesture 종료") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
