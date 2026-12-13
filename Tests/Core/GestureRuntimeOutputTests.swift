import GestureCore
import XCTest
@testable import FourGesture

@MainActor
final class GestureRuntimeOutputTests: XCTestCase {
    private static let drawnPoint = TouchPoint(x: 0.4, y: 0.6)

    func testWindowManipulationIgnoresEventsOutsideAPair() {
        let (runtime, recorder) = makeRuntime()

        runtime.handleOutput(.gestureEvents([.windowManipulation(.ended), .windowManipulation(.modeChanged(.resize))]))
        runtime.handleOutput(.gestureEvents([
            .windowManipulation(.began(.move)),
            .windowManipulation(.began(.resize)),
            .windowManipulation(.modeChanged(.resize)),
            .windowManipulation(.ended),
            .windowManipulation(.ended),
        ]))

        XCTAssertEqual(recorder.calls, [
            .beginWindowManipulation(.move),
            .changeWindowManipulationMode(.resize),
            .endWindowManipulation,
        ])
    }

    func testAutoScrollIgnoresEventsOutsideAPair() {
        let (runtime, recorder) = makeRuntime()

        runtime.handleOutput(.gestureEvents([.autoScroll(.changed(verticalPixels: 3)), .autoScroll(.ended)]))
        runtime.handleOutput(.gestureEvents([
            .autoScroll(.began(.right)),
            .autoScroll(.changed(verticalPixels: -2)),
            .autoScroll(.ended),
            .autoScroll(.changed(verticalPixels: 5)),
        ]))

        XCTAssertEqual(recorder.calls, [.beginAutoScroll(.right), .autoScroll(-2), .endAutoScroll])
    }

    func testOneFingerDrawingSavesAndHidesCursorAroundBeganAndRestoresAtEnd() {
        let (runtime, recorder) = makeRuntime()
        let began = CharacterDrawingEvent.began(.oneFinger, path: [])

        runtime.handleOutput(.gestureEvents([.characterDrawing(.extended(Self.drawnPoint))]))
        runtime.handleOutput(.gestureEvents([
            .characterDrawing(began),
            .characterDrawing(.extended(Self.drawnPoint)),
            .characterDrawing(.ended(.a)),
            .characterDrawing(.cancelled),
        ]))

        XCTAssertEqual(recorder.calls, [
            .saveCursor,
            .present(began),
            .hideCursor,
            .present(.extended(Self.drawnPoint)),
            .restoreCursor,
            .present(.ended(.a)),
        ])
    }

    func testTwoFingerDrawingLeavesCursorAlone() {
        let (runtime, recorder) = makeRuntime()
        let began = CharacterDrawingEvent.began(.twoFinger, path: [Self.drawnPoint])

        runtime.handleOutput(.gestureEvents([.characterDrawing(began), .characterDrawing(.cancelled)]))

        XCTAssertEqual(recorder.calls, [.present(began), .present(.cancelled)])
    }

    func testDiscreteGestureRunsItsResolvedAction() {
        let (runtime, recorder) = makeRuntime()
        var settings = GestureSettings.defaults
        settings.trackpadBindings.global[.threeFingerTap] = GestureBinding(.builtIn(.middleClick))
        runtime.apply(settings)

        runtime.handleOutput(.gestureEvents([.discrete(.trackpad(.threeFingerTap)), .discrete(.trackpad(.fourFingerTap))]))

        XCTAssertEqual(recorder.calls, [.perform(.builtIn(.middleClick), .trackpad(.threeFingerTap), .defaults)])
        XCTAssertEqual(runtime.status.lastRecognizedGesture, .trackpad(.fourFingerTap))
    }

    func testActionsReceiveTheAppliedActionOptions() {
        let (runtime, recorder) = makeRuntime()
        var settings = GestureSettings.defaults
        settings.actionOptions.scrollToEdgeMethod = .commandArrow
        settings.trackpadBindings.global[.fourFingerTap] = GestureBinding(.builtIn(.scrollToTop))
        runtime.apply(settings)

        runtime.handleOutput(.gestureEvents([.discrete(.trackpad(.fourFingerTap))]))
        runtime.handleOutput(.clickAction(.fourFingerClick, .builtIn(.scrollToBottom)))

        XCTAssertEqual(recorder.calls, [
            .perform(.builtIn(.scrollToTop), .trackpad(.fourFingerTap), settings.actionOptions),
            .perform(.builtIn(.scrollToBottom), .trackpad(.fourFingerClick), settings.actionOptions),
        ])
    }

    func testDiscreteGestureDoesNothingWhileRecognitionIsInactive() {
        let (runtime, recorder) = makeRuntime()

        runtime.handleOutput(.gestureEvents([.discrete(.trackpad(.threeFingerTap))]))

        XCTAssertTrue(recorder.calls.isEmpty)
    }

    func testQueuedClickActionRuns() {
        let (runtime, recorder) = makeRuntime()

        runtime.handleOutput(.clickAction(.fourFingerClick, .builtIn(.missionControl)))

        XCTAssertEqual(recorder.calls, [.perform(.builtIn(.missionControl), .trackpad(.fourFingerClick), .defaults)])
        XCTAssertEqual(runtime.status.lastRecognizedGesture, .trackpad(.fourFingerClick))
    }

    private func makeRuntime() -> (GestureRuntime, RuntimeRecordingEffects) {
        let recorder = RuntimeRecordingEffects()
        let runtime = GestureRuntime(
            presenter: recorder,
            makeRecognizer: { PipelineRecordingRecognizer(configuration: $0) },
            makeEffects: { _, _ in recorder.systemEffects }
        )
        return (runtime, recorder)
    }
}
