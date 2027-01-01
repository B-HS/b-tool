import Carbon.HIToolbox
import Foundation

enum WindowArrangement: String, CaseIterable, Identifiable {
    enum Group: CaseIterable, Identifiable {
        case halves
        case quarters
        case size
        case displays

        var id: Self { self }

        var title: LocalizedStringResource {
            switch self {
            case .halves: "절반"
            case .quarters: "모서리"
            case .size: "크기와 위치"
            case .displays: "디스플레이"
            }
        }

        var arrangements: [WindowArrangement] {
            switch self {
            case .halves: [.leftHalf, .rightHalf, .centerHalf, .topHalf, .bottomHalf]
            case .quarters: [.topLeft, .topRight, .bottomLeft, .bottomRight]
            case .size: [.maximized, .almostMaximized, .fullHeight, .larger, .smaller, .centered, .restore]
            case .displays: [.nextDisplay, .previousDisplay]
            }
        }
    }

    case leftHalf
    case rightHalf
    case centerHalf
    case topHalf
    case bottomHalf
    case topLeft
    case topRight
    case bottomLeft
    case bottomRight
    case maximized
    case almostMaximized
    case fullHeight
    case larger
    case smaller
    case centered
    case restore
    case nextDisplay
    case previousDisplay

    static let restoreTitle: LocalizedStringResource = "이전 크기로"

    var id: String { rawValue }

    var placement: WindowPlacement? {
        WindowPlacement(rawValue: rawValue)
    }

    var title: LocalizedStringResource {
        placement?.title ?? Self.restoreTitle
    }

    var defaultShortcut: Shortcut? {
        let key: Int
        var modifiers = controlKey | optionKey
        switch self {
        case .leftHalf: key = kVK_LeftArrow
        case .rightHalf: key = kVK_RightArrow
        case .topHalf: key = kVK_UpArrow
        case .bottomHalf: key = kVK_DownArrow
        case .topLeft: key = kVK_ANSI_U
        case .topRight: key = kVK_ANSI_I
        case .bottomLeft: key = kVK_ANSI_J
        case .bottomRight: key = kVK_ANSI_K
        case .maximized: key = kVK_Return
        case .fullHeight:
            key = kVK_UpArrow
            modifiers |= shiftKey
        case .larger: key = kVK_ANSI_Equal
        case .smaller: key = kVK_ANSI_Minus
        case .centered: key = kVK_ANSI_C
        case .restore: key = kVK_Delete
        case .nextDisplay:
            key = kVK_RightArrow
            modifiers |= cmdKey
        case .previousDisplay:
            key = kVK_LeftArrow
            modifiers |= cmdKey
        case .centerHalf, .almostMaximized:
            return nil
        }
        return Shortcut(keyCode: UInt32(key), modifiers: UInt32(modifiers))
    }
}

extension WindowPlacement {
    var title: LocalizedStringResource {
        switch self {
        case .leftHalf: "왼쪽 절반"
        case .rightHalf: "오른쪽 절반"
        case .centerHalf: "가운데 절반"
        case .topHalf: "위쪽 절반"
        case .bottomHalf: "아래쪽 절반"
        case .topLeft: "왼쪽 위"
        case .topRight: "오른쪽 위"
        case .bottomLeft: "왼쪽 아래"
        case .bottomRight: "오른쪽 아래"
        case .maximized: "최대화"
        case .almostMaximized: "거의 최대화"
        case .fullHeight: "높이만 최대화"
        case .larger: "크기 늘리기"
        case .smaller: "크기 줄이기"
        case .centered: "가운데로"
        case .nextDisplay: "다음 디스플레이로"
        case .previousDisplay: "이전 디스플레이로"
        }
    }
}
