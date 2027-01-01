import ApplicationServices
import Foundation
import GestureCore

@MainActor
protocol EventTapControlling: AnyObject {
    var isEventTapActive: Bool { get }
    func installEventTap()
    func removeEventTap()
}

@MainActor
protocol GestureActionPerforming: AnyObject {
    func perform(
        _ action: GestureAction,
        for gesture: GestureID,
        in applicationContext: ApplicationContext,
        options: ActionOptions
    )
}

@MainActor
protocol WindowManipulationPerforming: AnyObject {
    func beginWindowManipulation(_ mode: WindowManipulationMode, cancel: @escaping @MainActor () -> Void)
    func changeWindowManipulationMode(to mode: WindowManipulationMode)
    func endWindowManipulation()
}

@MainActor
protocol AutoScrollPerforming: AnyObject {
    func beginAutoScroll(from edge: SideScrollEdge)
    func autoScroll(verticalPixels: Double)
    func endAutoScroll()
}

@MainActor
protocol DrawingCursorControlling: AnyObject {
    func saveCursorForDrawing()
    func hideCursorForDrawing()
    func restoreCursorAfterDrawing()
}

@MainActor
protocol CursorApplicationLocating: AnyObject {
    func locate() async -> CursorApplication?
}

@MainActor
struct SystemEffects {
    private static let screenIsLockedSessionKey = "CGSSessionScreenIsLocked"

    let eventTap: any EventTapControlling
    let actions: any GestureActionPerforming
    let windowManipulation: any WindowManipulationPerforming
    let autoScroll: any AutoScrollPerforming
    let drawingCursor: any DrawingCursorControlling
    let cursorApplication: any CursorApplicationLocating

    static func live(pipeline: TouchPipeline, presenter: any GestureFeedbackPresenting) -> SystemEffects {
        let input = SyntheticInputPoster()
        let windows = AccessibilityWindowController()
        let isAccessibilityTrusted: @MainActor () -> Bool = { AXIsProcessTrusted() }
        let isScreenLocked: @MainActor () -> Bool = {
            (CGSessionCopyCurrentDictionary() as? [String: Any])?[screenIsLockedSessionKey] as? Bool ?? false
        }
        return SystemEffects(
            eventTap: EventTap(pipeline: pipeline),
            actions: GestureActionPerformer(
                input: input,
                windows: windows,
                system: SystemCommandPerformer(),
                presenter: presenter,
                isAccessibilityTrusted: isAccessibilityTrusted,
                isScreenLocked: isScreenLocked
            ),
            windowManipulation: WindowManipulator(
                windows: windows,
                input: input,
                presenter: presenter,
                isAccessibilityTrusted: isAccessibilityTrusted
            ),
            autoScroll: AutoScroller(input: input, presenter: presenter, isAccessibilityTrusted: isAccessibilityTrusted),
            drawingCursor: DrawingCursorController(input: input),
            cursorApplication: CursorApplicationLocator()
        )
    }
}
