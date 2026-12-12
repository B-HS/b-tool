import CoreGraphics
import GestureCore
import XCTest
@testable import FourGesture

@MainActor
final class GestureActionPerformerTests: XCTestCase {
    private static let editorContext = ApplicationContext(
        cursor: CursorApplication(bundleIdentifier: "com.example.editor", isOverFinderScrollArea: false),
        frontmostBundleIdentifier: "com.example.editor"
    )
    private static let commandQ = KeyCombination(key: .character("q"), modifiers: .command)
    private static let tabKey: CGKeyCode = 0x30
    private static let scriptWaitLimit = 100

    func testStepsRunInPlannedOrder() {
        let (performer, recorder) = makePerformer()

        perform(performer, .builtIn(.quit), for: .trackpad(.oneFixPressTwoSlideDown))

        XCTAssertEqual(recorder.calls, [.activateWindowUnderCursor, .postKeys(Self.commandQ), .postLeftButtonRelease])
    }

    func testKeysAreNotSentWhenNoWindowUnderTheCursorCanBeActivated() {
        let (performer, recorder) = makePerformer()
        recorder.activatesWindow = false

        perform(performer, .builtIn(.closeTab), for: .trackpad(.oneFixTwoSlideDown))
        perform(performer, .builtIn(.quit), for: .trackpad(.oneFixPressTwoSlideDown))
        perform(performer, .builtIn(.fullScreen), for: .trackpad(.fourSwipeUp))

        XCTAssertEqual(recorder.calls, [.activateWindowUnderCursor, .activateWindowUnderCursor, .activateWindowUnderCursor])
    }

    func testStepsWithoutActivationStillRunWhenNoWindowCanBeActivated() {
        let (performer, recorder) = makePerformer()
        recorder.activatesWindow = false

        perform(performer, .builtIn(.nextTab), for: .trackpad(.oneFixRightTap))
        perform(performer, .builtIn(.closeTab), for: .character(.w))

        XCTAssertEqual(recorder.calls, [
            .postKeys(KeyCombination(key: .virtualKey(Self.tabKey), modifiers: .control)),
            .postKeys(KeyCombination(key: .character("w"), modifiers: .command)),
        ])
    }

    func testNothingRunsWhileTheScreenIsLocked() {
        let (performer, recorder) = makePerformer(isAccessibilityTrusted: false, isScreenLocked: true)

        perform(performer, .builtIn(.quit), for: .trackpad(.oneFixPressTwoSlideDown))
        perform(performer, .launchApplication(ApplicationIdentity(bundleIdentifier: "com.example.app", displayName: "App")), for: .character(.a))
        perform(performer, .openFile(path: "/tmp/tidy.scpt"), for: .trackpad(.fourFingerTap))

        XCTAssertTrue(recorder.calls.isEmpty)
    }

    func testMissingAccessibilityPermissionIsPresentedInsteadOfPostingInput() {
        let (performer, recorder) = makePerformer(isAccessibilityTrusted: false)

        perform(performer, .builtIn(.closeTab), for: .trackpad(.oneFixTwoSlideDown))
        perform(performer, .builtIn(.maximize), for: .character(.slashUp))

        let failure = RecordingActionEffects.Call.presentActionFailure(ActionFailure.accessibilityPermissionMissing.message)
        XCTAssertEqual(recorder.calls, [failure, failure])
    }

    func testSystemCommandsAndOpeningRunWithoutAccessibilityPermission() {
        let (performer, recorder) = makePerformer(isAccessibilityTrusted: false)

        perform(performer, .builtIn(.missionControl), for: .trackpad(.fourSwipeUp))
        perform(performer, .openURL("https://example.com"), for: .character(.b))

        XCTAssertEqual(recorder.calls, [.send(.missionControl), .openURL("https://example.com")])
    }

    func testFullScreenFallsBackToKeysWhenAccessibilityCannotToggleIt() {
        let (performer, recorder) = makePerformer()
        recorder.togglesFullScreen = false

        perform(performer, .builtIn(.fullScreen), for: .trackpad(.fourSwipeUp))

        XCTAssertEqual(recorder.calls, [
            .activateWindowUnderCursor,
            .toggleFullScreen(.underCursor),
            .postKeys(KeyCombination(key: .character("f"), modifiers: [.control, .command])),
        ])
    }

    func testFullScreenSkipsKeysWhenAccessibilityToggledIt() {
        let (performer, recorder) = makePerformer()

        perform(performer, .builtIn(.fullScreen), for: .character(.f))

        XCTAssertEqual(recorder.calls, [.toggleFullScreen(.frontmost)])
    }

    func testSystemFailureIsPresented() {
        let (performer, recorder) = makePerformer()
        let application = ApplicationIdentity(bundleIdentifier: "com.example.missing", displayName: "Missing")
        let failure = ActionFailure.applicationNotFound(application.displayName)
        recorder.systemFailure = failure

        perform(performer, .launchApplication(application), for: .trackpad(.fourFingerTap))

        XCTAssertEqual(recorder.calls, [.launchApplication(application), .presentActionFailure(failure.message)])
    }

    func testScriptFailureIsPresentedWhenTheScriptFinishes() async {
        let (performer, recorder) = makePerformer(isAccessibilityTrusted: false)
        let failure = ActionFailure.scriptFailed("tidy.scpt", detail: "-1743")
        recorder.systemFailure = failure

        perform(performer, .openFile(path: "/tmp/tidy.scpt"), for: .trackpad(.fourFingerTap))
        for _ in 0..<Self.scriptWaitLimit where recorder.calls.count < 2 {
            await Task.yield()
        }

        XCTAssertEqual(recorder.calls, [.runScript("/tmp/tidy.scpt"), .presentActionFailure(failure.message)])
    }

    func testActionsWithoutStepsDoNothing() {
        let (performer, recorder) = makePerformer(isAccessibilityTrusted: false)

        perform(performer, GestureAction.none, for: .trackpad(.fourFingerTap))
        perform(performer, .builtIn(.moveResize), for: .trackpad(.oneFixOneSlide))
        perform(performer, .builtIn(.selectTabAboveCursor), for: .trackpad(.fourFingerTap))

        XCTAssertTrue(recorder.calls.isEmpty)
    }

    private func perform(_ performer: GestureActionPerformer, _ action: GestureAction, for gesture: GestureID) {
        performer.perform(action, for: gesture, in: Self.editorContext, options: .defaults)
    }

    private func makePerformer(
        isAccessibilityTrusted: Bool = true,
        isScreenLocked: Bool = false
    ) -> (GestureActionPerformer, RecordingActionEffects) {
        let recorder = RecordingActionEffects()
        let performer = GestureActionPerformer(
            input: recorder,
            windows: recorder,
            system: recorder,
            presenter: recorder,
            isAccessibilityTrusted: { isAccessibilityTrusted },
            isScreenLocked: { isScreenLocked }
        )
        return (performer, recorder)
    }
}
