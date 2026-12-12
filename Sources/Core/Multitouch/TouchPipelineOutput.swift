import Foundation
import GestureCore

enum TouchPipelineOutput: Hashable, Sendable {
    case touchBegan
    case touchEnded
    case gestureEvents([GestureEvent])
    case clickAction(TrackpadGesture, GestureAction)
}

enum ClickDecision: Hashable, Sendable {
    case pass
    case suppress
    case convert(ClickConversion)
}
