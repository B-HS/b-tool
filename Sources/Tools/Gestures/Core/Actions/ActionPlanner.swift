import CoreGraphics
import Foundation
import GestureCore

enum ActionStep: Hashable, Sendable {
    case activateWindowUnderCursor
    case postKeys(KeyCombination)
    case postMediaKey(MediaKey)
    case postClick(ClickConversion)
    case toggleFullScreen(WindowTarget, fallback: KeyCombination?)
    case minimize(WindowTarget)
    case zoom(WindowTarget)
    case place(WindowPlacement, WindowTarget)
    case restorePlacement(WindowTarget)
    case closeAllWindows(bundleIdentifier: String)
    case selectTabUnderCursor
    case sendSystemCommand(SystemCommand)
    case launchApplication(ApplicationIdentity)
    case launchDefaultBrowser
    case openFile(path: String)
    case runScript(path: String)
    case openURL(String)
    case releaseLeftButton

    var requiresAccessibility: Bool {
        switch self {
        case .activateWindowUnderCursor, .postKeys, .postMediaKey, .postClick, .toggleFullScreen, .minimize, .zoom,
             .place, .restorePlacement, .closeAllWindows, .selectTabUnderCursor, .releaseLeftButton:
            true
        case .sendSystemCommand, .launchApplication, .launchDefaultBrowser, .openFile, .runScript, .openURL:
            false
        }
    }
}

enum ActionPlanner {
    private struct Target {
        let bundleIdentifier: String?
        let frontmostBundleIdentifier: String?
        let window: WindowTarget
        let activation: [ActionStep]
    }

    private enum BundleIdentifier {
        static let safari = "com.apple.Safari"
        static let mail = "com.apple.mail"
        static let finder = "com.apple.finder"
        static let terminal = "com.apple.Terminal"
        static let word = "com.microsoft.Word"
        static let withoutRefresh: Set<String> = ["com.apple.Preview", "com.apple.iChat", "com.apple.MobileSMS"]
    }

    private enum VirtualKey {
        static let tab: CGKeyCode = 0x30
        static let home: CGKeyCode = 0x73
        static let end: CGKeyCode = 0x77
        static let upArrow: CGKeyCode = 0x7E
        static let downArrow: CGKeyCode = 0x7D
    }

    private static let finder = ApplicationIdentity(bundleIdentifier: BundleIdentifier.finder, displayName: "Finder")
    private static let scriptExtensions: Set<String> = ["scpt", "scptd"]

    static func steps(
        for action: GestureAction,
        gesture: GestureID,
        in applicationContext: ApplicationContext,
        options: ActionOptions
    ) -> [ActionStep] {
        let target = switch gesture.applicationScope {
        case .underCursor:
            Target(
                bundleIdentifier: applicationContext.cursor.bundleIdentifier,
                frontmostBundleIdentifier: applicationContext.frontmostBundleIdentifier,
                window: .underCursor,
                activation: [.activateWindowUnderCursor]
            )
        case .frontmost:
            Target(
                bundleIdentifier: applicationContext.frontmostBundleIdentifier,
                frontmostBundleIdentifier: applicationContext.frontmostBundleIdentifier,
                window: .frontmost,
                activation: []
            )
        }
        let steps = actionSteps(for: action, target: target, options: options)
        guard !steps.isEmpty, case .trackpad(let trackpadGesture) = gesture, trackpadGesture.holdsPhysicalPress else {
            return steps
        }
        return steps + [.releaseLeftButton]
    }

    private static func actionSteps(for action: GestureAction, target: Target, options: ActionOptions) -> [ActionStep] {
        switch action {
        case .none:
            []
        case .builtIn(let builtInAction):
            builtInSteps(for: builtInAction, target: target, options: options)
        case .keyboardShortcut(let shortcut):
            target.activation + [keys(.virtualKey(shortcut.keyCode), shortcut.modifiers)]
        case .launchApplication(let application):
            [.launchApplication(application)]
        case .openFile(let path):
            scriptExtensions.contains(URL(fileURLWithPath: path).pathExtension.lowercased())
                ? [.runScript(path: path)]
                : [.openFile(path: path)]
        case .openURL(let address):
            [.openURL(address)]
        }
    }

    private static func builtInSteps(for action: BuiltInAction, target: Target, options: ActionOptions) -> [ActionStep] {
        let application = target.bundleIdentifier
        switch action {
        case .previousTab:
            return [keys(.virtualKey(VirtualKey.tab), [.control, .shift])]
        case .nextTab:
            return [keys(.virtualKey(VirtualKey.tab), .control)]
        case .newTab:
            return [command("t")]
        case .openLinkInNewTab:
            return [.postClick(.commandLeft)]
        case .closeTab:
            return target.activation + [command("w")]
        case .reopenClosedTab:
            return [target.frontmostBundleIdentifier == BundleIdentifier.safari ? command("z") : command("t", plus: .shift)]
        case .selectTabAboveCursor:
            return application == BundleIdentifier.safari ? [.selectTabUnderCursor] : []
        case .refresh:
            return refreshSteps(in: application, activation: target.activation)
        case .quit:
            return application == BundleIdentifier.finder
                ? [.closeAllWindows(bundleIdentifier: BundleIdentifier.finder)]
                : target.activation + [command("q")]
        case .hide:
            return target.activation + [command("h")]
        case .new:
            return [command("n")]
        case .open:
            return [command("o")]
        case .save:
            return [command("s")]
        case .copy:
            return [command("c")]
        case .paste:
            return [command("v")]
        case .fullScreen:
            return target.activation + [.toggleFullScreen(target.window, fallback: fullScreenKeys(in: application))]
        case .minimize:
            return target.activation + [.minimize(target.window)]
        case .zoom:
            return target.activation + [.zoom(target.window)]
        case .maximize, .maximizeLeft, .maximizeRight, .maximizeTop, .maximizeBottom, .maximizeCenter, .quarterTopLeft,
             .quarterTopRight, .quarterBottomLeft, .quarterBottomRight, .almostMaximize, .maximizeHeight, .enlargeWindow,
             .shrinkWindow, .centerWindow, .moveToNextDisplay, .moveToPreviousDisplay:
            return target.activation + (action.windowPlacement.map { [.place($0, target.window)] } ?? [])
        case .unmaximize:
            return target.activation + [.restorePlacement(target.window)]
        case .showDesktop:
            return [.sendSystemCommand(.showDesktop)]
        case .missionControl:
            return [.sendSystemCommand(.missionControl)]
        case .launchpad:
            return [.sendSystemCommand(.launchpad)]
        case .applicationWindows:
            return [.sendSystemCommand(.applicationWindows)]
        case .applicationSwitcher:
            return [.sendSystemCommand(.applicationSwitcher)]
        case .scrollToTop:
            return target.activation + [scrollKeys(toTop: true, in: application, method: options.scrollToEdgeMethod)]
        case .scrollToBottom:
            return target.activation + [scrollKeys(toTop: false, in: application, method: options.scrollToEdgeMethod)]
        case .leftClick:
            return [.postClick(.left)]
        case .middleClick:
            return [.postClick(.middle)]
        case .rightClick:
            return [.postClick(.right)]
        case .playPause:
            return [.postMediaKey(.playPause)]
        case .nextTrack:
            return [.postMediaKey(.nextTrack)]
        case .previousTrack:
            return [.postMediaKey(.previousTrack)]
        case .volumeUp:
            return [.postMediaKey(.volumeUp)]
        case .volumeDown:
            return [.postMediaKey(.volumeDown)]
        case .brightnessUp:
            return [.postMediaKey(.brightnessUp)]
        case .brightnessDown:
            return [.postMediaKey(.brightnessDown)]
        case .launchBrowser:
            return [.launchDefaultBrowser]
        case .launchFinder:
            return [.launchApplication(finder)]
        case .moveResize, .autoScroll:
            return []
        }
    }

    private static func refreshSteps(in application: String?, activation: [ActionStep]) -> [ActionStep] {
        if application == BundleIdentifier.mail {
            return activation + [command("n", plus: .shift)]
        }
        if let application, BundleIdentifier.withoutRefresh.contains(application) {
            return []
        }
        return activation + [command("r")]
    }

    private static func fullScreenKeys(in application: String?) -> KeyCombination? {
        switch application {
        case BundleIdentifier.terminal:
            KeyCombination(key: .character("f"), modifiers: [.option, .command])
        case BundleIdentifier.finder:
            nil
        default:
            KeyCombination(key: .character("f"), modifiers: [.control, .command])
        }
    }

    private static func scrollKeys(toTop: Bool, in application: String?, method: ScrollToEdgeMethod) -> ActionStep {
        if application == BundleIdentifier.word {
            return keys(.virtualKey(toTop ? VirtualKey.home : VirtualKey.end), .command)
        }
        return switch method {
        case .homeEnd:
            keys(.virtualKey(toTop ? VirtualKey.home : VirtualKey.end), [])
        case .commandArrow:
            keys(.virtualKey(toTop ? VirtualKey.upArrow : VirtualKey.downArrow), .command)
        }
    }

    private static func command(_ character: Character, plus modifiers: KeyModifiers = []) -> ActionStep {
        keys(.character(character), modifiers.union(.command))
    }

    private static func keys(_ key: KeyCombination.Key, _ modifiers: KeyModifiers) -> ActionStep {
        .postKeys(KeyCombination(key: key, modifiers: modifiers))
    }
}

extension BuiltInAction {
    var windowPlacement: WindowPlacement? {
        switch self {
        case .maximize: .maximized
        case .maximizeLeft: .leftHalf
        case .maximizeRight: .rightHalf
        case .maximizeTop: .topHalf
        case .maximizeBottom: .bottomHalf
        case .maximizeCenter: .centerHalf
        case .quarterTopLeft: .topLeft
        case .quarterTopRight: .topRight
        case .quarterBottomLeft: .bottomLeft
        case .quarterBottomRight: .bottomRight
        case .almostMaximize: .almostMaximized
        case .maximizeHeight: .fullHeight
        case .enlargeWindow: .larger
        case .shrinkWindow: .smaller
        case .centerWindow: .centered
        case .moveToNextDisplay: .nextDisplay
        case .moveToPreviousDisplay: .previousDisplay
        default: nil
        }
    }
}
