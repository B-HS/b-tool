import Foundation
import GestureCore
import GestureEngine

struct DelimitedTrackpadGestureRecognizer: GestureRecognizer {
    static let delimiter = GestureEvent.autoScroll(.changed(verticalPixels: -.infinity))

    private var engine: TrackpadGestureRecognizer

    var configuration: GestureRecognizerConfiguration {
        engine.configuration
    }

    var nextDeadline: TimeInterval? {
        engine.nextDeadline
    }

    init(configuration: GestureRecognizerConfiguration) {
        engine = TrackpadGestureRecognizer(configuration: configuration)
    }

    mutating func configure(_ configuration: GestureRecognizerConfiguration) -> [GestureEvent] {
        engine.configure(configuration)
    }

    mutating func process(_ frame: TouchFrame) -> [GestureEvent] {
        engine.process(frame)
    }

    mutating func advance(to timestamp: TimeInterval) -> [GestureEvent] {
        engine.advance(to: timestamp) + [Self.delimiter]
    }

    mutating func buttonDown(_ click: PhysicalClick) -> ClickAssessment {
        engine.buttonDown(click)
    }

    mutating func buttonUp(_ click: PhysicalClick) -> [GestureEvent] {
        engine.buttonUp(click)
    }

    mutating func assessScroll(_ scroll: ScrollSample) -> InputDisposition {
        engine.assessScroll(scroll)
    }

    mutating func cancelWindowManipulation(at timestamp: TimeInterval) -> [GestureEvent] {
        engine.cancelWindowManipulation(at: timestamp)
    }

    mutating func reset() -> [GestureEvent] {
        engine.reset()
    }
}
