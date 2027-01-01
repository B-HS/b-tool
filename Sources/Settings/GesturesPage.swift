import SwiftUI

struct GesturesPage: View {
    enum Tab: CaseIterable {
        case gestures
        case characters
        case recognition
        case status
    }

    @State var tab = Tab.gestures

    var body: some View {
        VStack(spacing: 0) {
            PageTabs(choices: [
                Choice(.gestures, "제스처"), Choice(.characters, "문자"), Choice(.recognition, "인식"), Choice(.status, "상태"),
            ], selection: $tab)
            switch tab {
            case .gestures: GestureSettingsView()
            case .characters: CharacterSettingsView()
            case .recognition: RecognitionSettingsView()
            case .status: GestureStatusView()
            }
        }
    }
}
