import AppKit
import SwiftUI

struct MenuBarMenu: View {
    let openSettings: @MainActor () -> Void

    @Environment(AppModel.self) private var model

    var body: some View {
        Text(verbatim: model.activityStatus.localizedTitle)
        Button {
            model.settings.isEnabled.toggle()
        } label: {
            Text(model.settings.isEnabled ? "FourGesture 끄기" : "FourGesture 켜기")
        }
        Divider()
        Button("설정 열기…", action: openSettings)
            .keyboardShortcut(",")
        Divider()
        Button("FourGesture 종료") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }
}
