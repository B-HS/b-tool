import Foundation
import GestureCore

extension CharacterGesture: BindingEditorGesture {
    static var editorSections: [BindingEditorSection<CharacterGesture>] {
        [
            BindingEditorSection(title: String(localized: "글자"), gestures: allCases.filter(\.isLetter)),
            BindingEditorSection(title: String(localized: "방향"), gestures: allCases.filter { !$0.isLetter }),
        ]
    }

    var displayName: String {
        switch self {
        case .up: "Up"
        case .down: "Down"
        case .left: "Left"
        case .right: "Right"
        case .leftRight: "Left-Right"
        case .rightLeft: "Right-Left"
        case .upLeft: "Up-Left"
        case .upRight: "Up-Right"
        case .leftUp: "Left-Up"
        case .rightUp: "Right-Up"
        case .slashUp: "/ Up"
        case .slashDown: "/ Down"
        case .backslashUp: "\\ Up"
        case .backslashDown: "\\ Down"
        default: rawValue.uppercased()
        }
    }

    var summary: String? {
        switch self {
        case .up: "↑"
        case .down: "↓"
        case .left: "←"
        case .right: "→"
        case .leftRight: "← →"
        case .rightLeft: "→ ←"
        case .upLeft: "↑ ←"
        case .upRight: "↑ →"
        case .leftUp: "← ↑"
        case .rightUp: "→ ↑"
        case .slashUp: "↗"
        case .slashDown: "↙"
        case .backslashUp: "↖"
        case .backslashDown: "↘"
        default: nil
        }
    }
}
