import CoreGraphics
import Foundation
import GestureCore

struct KeyCombination: Hashable, Sendable {
    enum Key: Hashable, Sendable {
        case character(Character)
        case virtualKey(CGKeyCode)
    }

    var key: Key
    var modifiers: KeyModifiers
}

enum MediaKey: Int, Hashable, Sendable {
    case volumeUp = 0
    case volumeDown = 1
    case brightnessUp = 2
    case brightnessDown = 3
    case playPause = 16
    case nextTrack = 19
    case previousTrack = 20
}

@MainActor
protocol SyntheticInputPosting: AnyObject {
    func postKeys(_ combination: KeyCombination)
    func postMediaKey(_ mediaKey: MediaKey)
    func postClick(_ click: ClickConversion)
    func postLeftButtonRelease()
    func postScroll(verticalPixels: Int32)
    func moveCursor(to location: CGPoint)
}
