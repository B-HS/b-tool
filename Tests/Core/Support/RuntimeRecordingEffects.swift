import CoreGraphics
import GestureCore
@testable import FourGesture

@MainActor
final class RuntimeRecordingEffects: EventTapControlling, GestureActionPerforming, WindowManipulationPerforming,
    AutoScrollPerforming, DrawingCursorControlling, GestureFeedbackPresenting {
    enum Call: Equatable {
        case perform(GestureAction, GestureID, ActionOptions)
        case beginWindowManipulation(WindowManipulationMode)
        case changeWindowManipulationMode(WindowManipulationMode)
        case endWindowManipulation
        case beginAutoScroll(SideScrollEdge)
        case autoScroll(Double)
        case endAutoScroll
        case saveCursor
        case hideCursor
        case restoreCursor
        case present(CharacterDrawingEvent)
    }

    private(set) var calls: [Call] = []

    var systemEffects: SystemEffects {
        SystemEffects(eventTap: self, actions: self, windowManipulation: self, autoScroll: self, drawingCursor: self)
    }

    var isEventTapActive: Bool {
        false
    }

    func installEventTap() {}

    func removeEventTap() {}

    func perform(
        _ action: GestureAction,
        for gesture: GestureID,
        in applicationContext: ApplicationContext,
        options: ActionOptions
    ) {
        calls.append(.perform(action, gesture, options))
    }

    func beginWindowManipulation(_ mode: WindowManipulationMode, cancel: @escaping @MainActor () -> Void) {
        calls.append(.beginWindowManipulation(mode))
    }

    func changeWindowManipulationMode(to mode: WindowManipulationMode) {
        calls.append(.changeWindowManipulationMode(mode))
    }

    func endWindowManipulation() {
        calls.append(.endWindowManipulation)
    }

    func beginAutoScroll(from edge: SideScrollEdge) {
        calls.append(.beginAutoScroll(edge))
    }

    func autoScroll(verticalPixels: Double) {
        calls.append(.autoScroll(verticalPixels))
    }

    func endAutoScroll() {
        calls.append(.endAutoScroll)
    }

    func saveCursorForDrawing() {
        calls.append(.saveCursor)
    }

    func hideCursorForDrawing() {
        calls.append(.hideCursor)
    }

    func restoreCursorAfterDrawing() {
        calls.append(.restoreCursor)
    }

    func present(_ event: CharacterDrawingEvent) {
        calls.append(.present(event))
    }

    func showWindowManipulation(_ mode: WindowManipulationMode, at location: CGPoint) {}

    func moveWindowManipulationIndicator(to location: CGPoint) {}

    func hideWindowManipulation() {}

    func presentActionFailure(_ message: String) {}
}
