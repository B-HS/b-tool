import XCTest
import GestureCore
import GestureEngine

func point(_ x: Double, _ y: Double) -> TouchPoint {
    TouchPoint(x: x, y: y)
}

func makeConfiguration(
    excluding excludedGestures: Set<TrackpadGesture> = [],
    parameters: RecognitionParameters = .defaults,
    characterRecognition: CharacterRecognitionSettings = .defaults,
    isEnabled: Bool = true
) -> GestureRecognizerConfiguration {
    GestureRecognizerConfiguration(
        isEnabled: isEnabled,
        parameters: parameters,
        characterRecognition: characterRecognition,
        availableGestures: Set(GestureID.allCases).subtracting(excludedGestures.map(GestureID.trackpad))
    )
}

struct GestureHarness {
    var script = TouchFrameScript()
    var recognizer: TrackpadGestureRecognizer
    private var playedFrameCount = 0

    init(configuration: GestureRecognizerConfiguration = makeConfiguration()) {
        recognizer = TrackpadGestureRecognizer(configuration: configuration)
    }

    var lastFrameTime: TimeInterval {
        script.frames.last?.timestamp ?? 0
    }

    mutating func play() -> [GestureEvent] {
        let pending = script.frames[playedFrameCount...]
        playedFrameCount = script.frames.count
        return pending.flatMap { recognizer.process($0) }
    }

    mutating func click(_ button: MouseButton = .left, after delay: TimeInterval = 0) -> ClickAssessment {
        recognizer.buttonDown(PhysicalClick(button: button, timestamp: lastFrameTime + delay))
    }

    mutating func release(_ button: MouseButton = .left) -> [GestureEvent] {
        recognizer.buttonUp(PhysicalClick(button: button, timestamp: lastFrameTime))
    }

    mutating func enterWindowManipulation(slidingDown: Bool = true) -> [GestureEvent] {
        script.touchDown(1, at: point(0.4, 0.5))
        script.hold(for: 0.1)
        script.touchDown(2, at: point(0.5, 0.5))
        script.move(2, to: point(0.5, slidingDown ? 0.35 : 0.65), over: 0.1)
        return play()
    }

    mutating func liftSlidingFinger() -> [GestureEvent] {
        script.lift(2)
        script.hold(for: 0.016)
        return play()
    }
}

extension Array where Element == GestureEvent {
    var trackpadGestures: [TrackpadGesture] {
        compactMap { event in
            guard case .discrete(.trackpad(let gesture)) = event else {
                return nil
            }
            return gesture
        }
    }

    var windowManipulationEvents: [WindowManipulationEvent] {
        compactMap { event in
            guard case .windowManipulation(let windowEvent) = event else {
                return nil
            }
            return windowEvent
        }
    }
}
