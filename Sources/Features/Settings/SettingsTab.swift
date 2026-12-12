import Foundation
import SwiftUI

enum SettingsTab: CaseIterable {
    case general
    case gestures
    case characters
    case recognition
    case about

    static let contentSize = CGSize(width: 780, height: 600)

    var localizedTitle: String {
        switch self {
        case .general:
            String(localized: "일반")
        case .gestures:
            String(localized: "제스처")
        case .characters:
            String(localized: "문자")
        case .recognition:
            String(localized: "인식")
        case .about:
            String(localized: "정보")
        }
    }

    var symbolName: String {
        switch self {
        case .general:
            "gearshape"
        case .gestures:
            "hand.tap"
        case .characters:
            "scribble.variable"
        case .recognition:
            "slider.horizontal.3"
        case .about:
            "info.circle"
        }
    }
}

struct SettingsTabView: View {
    let tab: SettingsTab

    var body: some View {
        content
            .frame(width: SettingsTab.contentSize.width, height: SettingsTab.contentSize.height)
    }

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .general:
            GeneralSettingsView()
        case .gestures:
            GestureSettingsView()
        case .characters:
            CharacterSettingsView()
        case .recognition:
            RecognitionSettingsView()
        case .about:
            AboutSettingsView()
        }
    }
}
