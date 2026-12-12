import Foundation
import GestureCore

struct CharacterDrawingRecognizer: Sendable {
    struct Step: Sendable {
        var events: [GestureEvent] = []
        var didBegin = false
        var recognizedCharacter: CharacterGesture?
    }

    private var twoFingerStart: TwoFingerDrawingStart?
    private var oneFingerStart: OneFingerDrawingStart?
    private var session: CharacterDrawingSession?

    var isDrawing: Bool {
        session != nil
    }

    var hintDeadline: TimeInterval? {
        session?.hintDeadline
    }

    mutating func step(_ context: RecognitionContext, canStart: Bool) -> Step {
        if var session {
            switch session.step(context) {
            case .drawing(let events):
                self.session = session
                return Step(events: events)
            case .ended(let character):
                self.session = nil
                return Step(events: [.characterDrawing(.ended(character))], recognizedCharacter: character)
            case .cancelled:
                self.session = nil
                return Step(events: [.characterDrawing(.cancelled)])
            }
        }
        if let path = stepTwoFingerStart(context, canStart: canStart) {
            oneFingerStart = nil
            session = CharacterDrawingSession(method: .twoFinger, path: path, context)
            return Step(events: [.characterDrawing(.began(.twoFinger, path: path))], didBegin: true)
        }
        if let point = stepOneFingerStart(context, canStart: canStart) {
            session = CharacterDrawingSession(method: .oneFinger, path: [point], context)
            return Step(
                events: [.characterDrawing(.began(.oneFinger, path: [])), .characterDrawing(.extended(point))],
                didBegin: true
            )
        }
        return Step()
    }

    mutating func showHint() -> [GestureEvent] {
        guard var session else {
            return []
        }
        let hint = session.showHint()
        self.session = session
        return [hint]
    }

    mutating func cancel() -> [GestureEvent] {
        abandonStarts()
        guard session != nil else {
            return []
        }
        session = nil
        return [.characterDrawing(.cancelled)]
    }

    mutating func abandonStarts() {
        twoFingerStart = nil
        oneFingerStart = nil
    }

    mutating func apply(_ settings: CharacterRecognitionSettings) -> [GestureEvent] {
        if !settings.isDrawingEnabled(.twoFinger) {
            twoFingerStart = nil
        }
        if !settings.isDrawingEnabled(.oneFinger) {
            oneFingerStart = nil
        }
        guard let session, !settings.isDrawingEnabled(session.method) else {
            return []
        }
        return cancel()
    }

    private mutating func stepTwoFingerStart(_ context: RecognitionContext, canStart: Bool) -> [TouchPoint]? {
        guard var start = twoFingerStart else {
            if canStart, context.characterRecognition.isDrawingEnabled(.twoFinger) {
                twoFingerStart = TwoFingerDrawingStart(context)
            }
            return nil
        }
        twoFingerStart = nil
        switch start.step(context) {
        case .pending:
            twoFingerStart = start
            return nil
        case .validated(let path):
            return path
        case .abandoned:
            return nil
        }
    }

    private mutating func stepOneFingerStart(_ context: RecognitionContext, canStart: Bool) -> TouchPoint? {
        guard var start = oneFingerStart else {
            if canStart, context.characterRecognition.isDrawingEnabled(.oneFinger) {
                oneFingerStart = OneFingerDrawingStart(context)
            }
            return nil
        }
        oneFingerStart = nil
        switch start.step(context) {
        case .pending:
            oneFingerStart = start
            return nil
        case .started(let point):
            return point
        case .abandoned:
            return nil
        }
    }
}

extension CharacterRecognitionSettings {
    func isDrawingEnabled(_ method: CharacterDrawingMethod) -> Bool {
        guard isEnabled else {
            return false
        }
        switch method {
        case .twoFinger:
            return isTwoFingerDrawingEnabled
        case .oneFinger:
            return isOneFingerDrawingEnabled
        }
    }
}
