import Foundation
import GestureCore

struct StubGestureRecognizer: GestureRecognizer {
    private(set) var configuration: GestureRecognizerConfiguration

    var nextDeadline: TimeInterval? {
        nil
    }

    init(configuration: GestureRecognizerConfiguration) {
        self.configuration = configuration
    }

    mutating func configure(_ configuration: GestureRecognizerConfiguration) -> [GestureEvent] {
        self.configuration = configuration
        return []
    }

    mutating func process(_ frame: TouchFrame) -> [GestureEvent] {
        []
    }

    mutating func advance(to timestamp: TimeInterval) -> [GestureEvent] {
        []
    }

    mutating func buttonDown(_ click: PhysicalClick) -> ClickAssessment {
        .pass
    }

    mutating func buttonUp(_ click: PhysicalClick) -> [GestureEvent] {
        []
    }

    mutating func assessScroll(_ scroll: ScrollSample) -> InputDisposition {
        .pass
    }

    mutating func cancelWindowManipulation(at timestamp: TimeInterval) -> [GestureEvent] {
        []
    }

    mutating func reset() -> [GestureEvent] {
        []
    }
}
