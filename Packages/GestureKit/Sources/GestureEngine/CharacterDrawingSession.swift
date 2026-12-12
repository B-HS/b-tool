import Foundation
import GestureCore

struct CharacterDrawingSession: Sendable {
    enum Outcome: Sendable {
        case drawing([GestureEvent])
        case ended(CharacterGesture?)
        case cancelled
    }

    private static let uncorrectedAspectRatio = 1.0

    let method: CharacterDrawingMethod
    private let aspectRatio: Double
    private var path: [TouchPoint]
    private var lastMovementTime: TimeInterval
    private var isHintVisible = false

    init(method: CharacterDrawingMethod, path: [TouchPoint], _ context: RecognitionContext) {
        self.method = method
        self.path = path
        aspectRatio = context.frame.surface.map { $0.widthMillimeters / $0.heightMillimeters } ?? Self.uncorrectedAspectRatio
        lastMovementTime = context.timestamp
    }

    var hintDeadline: TimeInterval? {
        guard !isHintVisible, path.count > 1 else {
            return nil
        }
        return lastMovementTime + GestureThresholds.drawingHintDelay
    }

    mutating func showHint() -> GestureEvent {
        isHintVisible = true
        return .characterDrawing(.hinted(recognizedCharacter))
    }

    mutating func step(_ context: RecognitionContext) -> Outcome {
        let fingers = context.frame.unfilteredFingers
        guard fingers.count <= method.fingerCount else {
            return .cancelled
        }
        guard fingers.count == method.fingerCount else {
            return .ended(recognizedCharacter)
        }
        let point = TouchPoint.mean(of: fingers.map(context.surfacePosition(of:)))
        guard point.distance(to: path[path.count - 1]) > GestureThresholds.drawingSegmentLength else {
            return .drawing([])
        }
        path.append(point)
        lastMovementTime = context.timestamp
        let clearedHint: [GestureEvent] = isHintVisible ? [.characterDrawing(.hintCleared)] : []
        isHintVisible = false
        return .drawing(clearedHint + [.characterDrawing(.extended(point))])
    }

    private var recognizedCharacter: CharacterGesture? {
        CharacterClassifier.classify(path, aspectRatio: aspectRatio)
    }
}

extension CharacterDrawingMethod {
    var fingerCount: Int {
        switch self {
        case .twoFinger:
            2
        case .oneFinger:
            1
        }
    }
}
