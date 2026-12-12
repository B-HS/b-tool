import Foundation
import GestureCore

/// A recognizer that accepts every input and never emits events or suppresses native input.
public struct InertGestureRecognizer: GestureRecognizer {
    public private(set) var configuration: GestureRecognizerConfiguration

    public var nextDeadline: TimeInterval? {
        nil
    }

    public init(configuration: GestureRecognizerConfiguration) {
        self.configuration = configuration
    }

    public mutating func configure(_ configuration: GestureRecognizerConfiguration) -> [GestureEvent] {
        self.configuration = configuration
        return []
    }

    public mutating func process(_ frame: TouchFrame) -> [GestureEvent] {
        []
    }

    public mutating func advance(to timestamp: TimeInterval) -> [GestureEvent] {
        []
    }

    public mutating func buttonDown(_ click: PhysicalClick) -> ClickAssessment {
        .pass
    }

    public mutating func buttonUp(_ click: PhysicalClick) -> [GestureEvent] {
        []
    }

    public mutating func assessScroll(_ scroll: ScrollSample) -> InputDisposition {
        .pass
    }

    public mutating func cancelWindowManipulation(at timestamp: TimeInterval) -> [GestureEvent] {
        []
    }

    public mutating func reset() -> [GestureEvent] {
        []
    }
}
