import CoreGraphics
import GestureCore
import XCTest
@testable import BTool

final class ActionPlannerTests: XCTestCase {
    private enum Application {
        static let editor = "com.example.editor"
        static let safari = "com.apple.Safari"
        static let mail = "com.apple.mail"
        static let finder = "com.apple.finder"
        static let terminal = "com.apple.Terminal"
        static let word = "com.microsoft.Word"
    }

    private enum Key {
        static let tab: CGKeyCode = 0x30
        static let home: CGKeyCode = 0x73
        static let end: CGKeyCode = 0x77
        static let upArrow: CGKeyCode = 0x7E
        static let downArrow: CGKeyCode = 0x7D
        static let slash: CGKeyCode = 0x2C
    }

    private static let builtInActionCount = 57
    private static let trackpadGesture = GestureID.trackpad(.fourFingerTap)
    private static let activate = ActionStep.activateWindowUnderCursor
    private static let finder = ApplicationIdentity(bundleIdentifier: Application.finder, displayName: "Finder")

    func testEveryBuiltInActionPlansItsDocumentedStepsForTrackpadGestures() {
        let activate = Self.activate
        let expected: [BuiltInAction: [ActionStep]] = [
            .previousTab: [keys(.virtualKey(Key.tab), [.control, .shift])],
            .nextTab: [keys(.virtualKey(Key.tab), .control)],
            .newTab: [command("t")],
            .openLinkInNewTab: [.postClick(.commandLeft)],
            .closeTab: [activate, command("w")],
            .reopenClosedTab: [command("t", [.shift])],
            .selectTabAboveCursor: [],
            .refresh: [activate, command("r")],
            .quit: [activate, command("q")],
            .hide: [activate, command("h")],
            .new: [command("n")],
            .open: [command("o")],
            .save: [command("s")],
            .copy: [command("c")],
            .paste: [command("v")],
            .fullScreen: [activate, .toggleFullScreen(.underCursor, fallback: combination("f", [.control, .command]))],
            .minimize: [activate, .minimize(.underCursor)],
            .zoom: [activate, .zoom(.underCursor)],
            .maximize: [activate, .place(.maximized, .underCursor)],
            .maximizeLeft: [activate, .place(.leftHalf, .underCursor)],
            .maximizeRight: [activate, .place(.rightHalf, .underCursor)],
            .maximizeTop: [activate, .place(.topHalf, .underCursor)],
            .maximizeBottom: [activate, .place(.bottomHalf, .underCursor)],
            .maximizeCenter: [activate, .place(.centerHalf, .underCursor)],
            .quarterTopLeft: [activate, .place(.topLeft, .underCursor)],
            .quarterTopRight: [activate, .place(.topRight, .underCursor)],
            .quarterBottomLeft: [activate, .place(.bottomLeft, .underCursor)],
            .quarterBottomRight: [activate, .place(.bottomRight, .underCursor)],
            .almostMaximize: [activate, .place(.almostMaximized, .underCursor)],
            .maximizeHeight: [activate, .place(.fullHeight, .underCursor)],
            .enlargeWindow: [activate, .place(.larger, .underCursor)],
            .shrinkWindow: [activate, .place(.smaller, .underCursor)],
            .centerWindow: [activate, .place(.centered, .underCursor)],
            .moveToNextDisplay: [activate, .place(.nextDisplay, .underCursor)],
            .moveToPreviousDisplay: [activate, .place(.previousDisplay, .underCursor)],
            .unmaximize: [activate, .restorePlacement(.underCursor)],
            .showDesktop: [.sendSystemCommand(.showDesktop)],
            .missionControl: [.sendSystemCommand(.missionControl)],
            .launchpad: [.sendSystemCommand(.launchpad)],
            .applicationWindows: [.sendSystemCommand(.applicationWindows)],
            .applicationSwitcher: [.sendSystemCommand(.applicationSwitcher)],
            .scrollToTop: [activate, keys(.virtualKey(Key.home), [])],
            .scrollToBottom: [activate, keys(.virtualKey(Key.end), [])],
            .leftClick: [.postClick(.left)],
            .middleClick: [.postClick(.middle)],
            .rightClick: [.postClick(.right)],
            .playPause: [.postMediaKey(.playPause)],
            .nextTrack: [.postMediaKey(.nextTrack)],
            .previousTrack: [.postMediaKey(.previousTrack)],
            .volumeUp: [.postMediaKey(.volumeUp)],
            .volumeDown: [.postMediaKey(.volumeDown)],
            .brightnessUp: [.postMediaKey(.brightnessUp)],
            .brightnessDown: [.postMediaKey(.brightnessDown)],
            .launchBrowser: [.launchDefaultBrowser],
            .launchFinder: [.launchApplication(Self.finder)],
            .moveResize: [],
            .autoScroll: [],
        ]

        XCTAssertEqual(expected.count, Self.builtInActionCount)
        XCTAssertEqual(Set(expected.keys), Set(BuiltInAction.allCases))
        for action in BuiltInAction.allCases {
            XCTAssertEqual(steps(.builtIn(action), cursorApplication: Application.editor), expected[action], "\(action)")
        }
    }

    func testApplicationSpecificKeyExceptions() {
        let activate = Self.activate
        let cases: [(BuiltInAction, String, [ActionStep])] = [
            (.selectTabAboveCursor, Application.safari, [.selectTabUnderCursor]),
            (.refresh, Application.mail, [activate, command("n", [.shift])]),
            (.refresh, "com.apple.Preview", []),
            (.refresh, "com.apple.iChat", []),
            (.refresh, "com.apple.MobileSMS", []),
            (.quit, Application.finder, [.closeAllWindows(bundleIdentifier: Application.finder)]),
            (.fullScreen, Application.terminal, [activate, .toggleFullScreen(.underCursor, fallback: combination("f", [.option, .command]))]),
            (.fullScreen, Application.finder, [activate, .toggleFullScreen(.underCursor, fallback: nil)]),
            (.scrollToTop, Application.word, [activate, keys(.virtualKey(Key.home), .command)]),
            (.scrollToBottom, Application.word, [activate, keys(.virtualKey(Key.end), .command)]),
        ]

        for (action, application, expected) in cases {
            XCTAssertEqual(steps(.builtIn(action), cursorApplication: application), expected, "\(action) in \(application)")
        }
    }

    func testReopenClosedTabFollowsTheFrontmostApplicationThatReceivesTheKeys() {
        let safariUnderCursor = ApplicationContext(
            cursor: CursorApplication(bundleIdentifier: Application.safari, isOverFinderScrollArea: false),
            frontmostBundleIdentifier: Application.editor
        )
        let safariInFront = ApplicationContext(
            cursor: CursorApplication(bundleIdentifier: Application.editor, isOverFinderScrollArea: false),
            frontmostBundleIdentifier: Application.safari
        )

        XCTAssertEqual(
            ActionPlanner.steps(for: .builtIn(.reopenClosedTab), gesture: Self.trackpadGesture, in: safariUnderCursor, options: .defaults),
            [command("t", [.shift])]
        )
        XCTAssertEqual(
            ActionPlanner.steps(for: .builtIn(.reopenClosedTab), gesture: Self.trackpadGesture, in: safariInFront, options: .defaults),
            [command("z")]
        )
    }

    func testScrollToEdgeMethodChoosesCommandArrowsOutsideWord() {
        let options = ActionOptions(scrollToEdgeMethod: .commandArrow)

        XCTAssertEqual(
            steps(.builtIn(.scrollToTop), cursorApplication: Application.editor, options: options),
            [Self.activate, keys(.virtualKey(Key.upArrow), .command)]
        )
        XCTAssertEqual(
            steps(.builtIn(.scrollToBottom), cursorApplication: Application.editor, options: options),
            [Self.activate, keys(.virtualKey(Key.downArrow), .command)]
        )
        XCTAssertEqual(
            steps(.builtIn(.scrollToTop), cursorApplication: Application.word, options: options),
            [Self.activate, keys(.virtualKey(Key.home), .command)]
        )
    }

    func testCharacterGesturesUseTheFrontmostApplicationWithoutActivation() {
        let context = ApplicationContext(
            cursor: CursorApplication(bundleIdentifier: Application.safari, isOverFinderScrollArea: false),
            frontmostBundleIdentifier: Application.mail
        )
        let character = GestureID.character(.w)

        XCTAssertEqual(ActionPlanner.steps(for: .builtIn(.closeTab), gesture: character, in: context, options: .defaults), [command("w")])
        XCTAssertEqual(
            ActionPlanner.steps(for: .builtIn(.refresh), gesture: character, in: context, options: .defaults),
            [command("n", [.shift])]
        )
        XCTAssertEqual(
            ActionPlanner.steps(for: .builtIn(.reopenClosedTab), gesture: character, in: context, options: .defaults),
            [command("t", [.shift])]
        )
        XCTAssertEqual(
            ActionPlanner.steps(for: .builtIn(.maximize), gesture: character, in: context, options: .defaults),
            [.place(.maximized, .frontmost)]
        )
        XCTAssertEqual(
            ActionPlanner.steps(for: .builtIn(.fullScreen), gesture: character, in: context, options: .defaults),
            [.toggleFullScreen(.frontmost, fallback: combination("f", [.control, .command]))]
        )
    }

    func testPhysicalPressGesturesReleaseTheButtonAfterTheirAction() {
        let pressGesture = GestureID.trackpad(.oneFixPressTwoSlideDown)
        let editor = context(cursorApplication: Application.editor)

        XCTAssertEqual(
            ActionPlanner.steps(for: .builtIn(.quit), gesture: pressGesture, in: editor, options: .defaults),
            [Self.activate, command("q"), .releaseLeftButton]
        )
        XCTAssertEqual(
            ActionPlanner.steps(for: .builtIn(.refresh), gesture: pressGesture, in: context(cursorApplication: "com.apple.Preview"), options: .defaults),
            []
        )
        XCTAssertEqual(
            ActionPlanner.steps(for: .builtIn(.quit), gesture: .trackpad(.oneFixTwoSlideDown), in: editor, options: .defaults),
            [Self.activate, command("q")]
        )
    }

    func testCustomActionsPlanTheirSteps() {
        let shortcut = KeyboardShortcut(keyCode: Key.slash, modifiers: [.command, .shift], keyLabel: "/")
        let application = ApplicationIdentity(bundleIdentifier: Application.editor, displayName: "Editor")

        XCTAssertEqual(
            steps(.keyboardShortcut(shortcut), cursorApplication: Application.editor),
            [Self.activate, keys(.virtualKey(Key.slash), [.command, .shift])]
        )
        XCTAssertEqual(
            ActionPlanner.steps(
                for: .keyboardShortcut(shortcut),
                gesture: .character(.k),
                in: context(cursorApplication: Application.editor),
                options: .defaults
            ),
            [keys(.virtualKey(Key.slash), [.command, .shift])]
        )
        XCTAssertEqual(steps(.launchApplication(application), cursorApplication: nil), [.launchApplication(application)])
        XCTAssertEqual(steps(.openFile(path: "/tmp/notes.txt"), cursorApplication: nil), [.openFile(path: "/tmp/notes.txt")])
        XCTAssertEqual(steps(.openFile(path: "/tmp/tidy.scpt"), cursorApplication: nil), [.runScript(path: "/tmp/tidy.scpt")])
        XCTAssertEqual(steps(.openFile(path: "/tmp/Tidy.SCPTD"), cursorApplication: nil), [.runScript(path: "/tmp/Tidy.SCPTD")])
        XCTAssertEqual(steps(.openURL("https://example.com"), cursorApplication: nil), [.openURL("https://example.com")])
        XCTAssertEqual(steps(GestureAction.none, cursorApplication: Application.editor), [])
    }

    func testOnlyInputAndWindowStepsNeedAccessibility() {
        let needsAccessibility: [ActionStep] = [
            Self.activate, command("w"), .postMediaKey(.playPause), .postClick(.middle), .minimize(.underCursor),
            .place(.maximized, .frontmost), .closeAllWindows(bundleIdentifier: Application.finder), .selectTabUnderCursor,
            .releaseLeftButton,
        ]
        let worksWithoutAccessibility: [ActionStep] = [
            .sendSystemCommand(.missionControl), .launchApplication(Self.finder), .launchDefaultBrowser,
            .openFile(path: "/tmp/notes.txt"), .runScript(path: "/tmp/tidy.scpt"), .openURL("https://example.com"),
        ]

        XCTAssertTrue(needsAccessibility.allSatisfy(\.requiresAccessibility))
        XCTAssertFalse(worksWithoutAccessibility.contains(where: \.requiresAccessibility))
    }

    func testSystemCommandsUseDockNotificationsWithLauncherFallbacks() {
        let missionControl = "/System/Applications/Mission Control.app"

        XCTAssertEqual(SystemCommand.missionControl.dockNotificationName, "com.apple.expose.awake")
        XCTAssertEqual(SystemCommand.showDesktop.dockNotificationName, "com.apple.showdesktop.awake")
        XCTAssertEqual(SystemCommand.applicationWindows.dockNotificationName, "com.apple.expose.front.awake")
        XCTAssertEqual(SystemCommand.launchpad.dockNotificationName, "com.apple.launchpad.toggle")
        XCTAssertEqual(SystemCommand.applicationSwitcher.dockNotificationName, "com.apple.appswitcher.awake")
        XCTAssertEqual(SystemCommand.missionControl.fallbackLaunch?.applicationPath, missionControl)
        XCTAssertEqual(SystemCommand.missionControl.fallbackLaunch?.arguments, ["0"])
        XCTAssertEqual(SystemCommand.showDesktop.fallbackLaunch?.arguments, ["1"])
        XCTAssertEqual(SystemCommand.applicationWindows.fallbackLaunch?.arguments, ["2"])
        XCTAssertEqual(SystemCommand.launchpad.fallbackLaunch?.applicationPath, "/System/Applications/Apps.app")
        XCTAssertNil(SystemCommand.applicationSwitcher.fallbackLaunch)
    }

    func testMediaKeysUseSystemAuxiliaryKeyTypes() {
        let keyTypes: [MediaKey: Int] = [
            .volumeUp: 0, .volumeDown: 1, .brightnessUp: 2, .brightnessDown: 3,
            .playPause: 16, .nextTrack: 19, .previousTrack: 20,
        ]

        for (mediaKey, keyType) in keyTypes {
            XCTAssertEqual(mediaKey.rawValue, keyType, "\(mediaKey)")
        }
    }

    private func steps(
        _ action: GestureAction,
        cursorApplication: String?,
        options: ActionOptions = .defaults
    ) -> [ActionStep] {
        ActionPlanner.steps(
            for: action,
            gesture: Self.trackpadGesture,
            in: context(cursorApplication: cursorApplication),
            options: options
        )
    }

    private func context(cursorApplication: String?) -> ApplicationContext {
        ApplicationContext(
            cursor: CursorApplication(bundleIdentifier: cursorApplication, isOverFinderScrollArea: false),
            frontmostBundleIdentifier: Application.editor
        )
    }

    private func combination(_ character: Character, _ modifiers: KeyModifiers) -> KeyCombination {
        KeyCombination(key: .character(character), modifiers: modifiers)
    }

    private func command(_ character: Character, _ modifiers: KeyModifiers = []) -> ActionStep {
        .postKeys(combination(character, modifiers.union(.command)))
    }

    private func keys(_ key: KeyCombination.Key, _ modifiers: KeyModifiers) -> ActionStep {
        .postKeys(KeyCombination(key: key, modifiers: modifiers))
    }
}
