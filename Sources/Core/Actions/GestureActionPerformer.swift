import Foundation
import GestureCore
import OSLog

@MainActor
final class GestureActionPerformer: GestureActionPerforming {
    private let input: any SyntheticInputPosting
    private let windows: any WindowControlling
    private let system: any SystemCommandPerforming
    private let presenter: any GestureFeedbackPresenting
    private let isAccessibilityTrusted: @MainActor () -> Bool
    private let isScreenLocked: @MainActor () -> Bool

    init(
        input: any SyntheticInputPosting,
        windows: any WindowControlling,
        system: any SystemCommandPerforming,
        presenter: any GestureFeedbackPresenting,
        isAccessibilityTrusted: @escaping @MainActor () -> Bool,
        isScreenLocked: @escaping @MainActor () -> Bool
    ) {
        self.input = input
        self.windows = windows
        self.system = system
        self.presenter = presenter
        self.isAccessibilityTrusted = isAccessibilityTrusted
        self.isScreenLocked = isScreenLocked
    }

    func perform(
        _ action: GestureAction,
        for gesture: GestureID,
        in applicationContext: ApplicationContext,
        options: ActionOptions
    ) {
        let steps = ActionPlanner.steps(for: action, gesture: gesture, in: applicationContext, options: options)
        guard !steps.isEmpty else {
            return
        }
        if isScreenLocked() {
            Logger.coreActions.coreLog(.info, "action for \(gesture.rawValue) skipped while the screen is locked")
            return
        }
        if steps.contains(where: \.requiresAccessibility), !isAccessibilityTrusted() {
            Logger.coreActions.coreLog(.notice, "action for \(gesture.rawValue) skipped without accessibility permission")
            presenter.presentActionFailure(ActionFailure.accessibilityPermissionMissing.message)
            return
        }
        for step in steps {
            guard run(step) else {
                Logger.coreActions.coreLog(.info, "action for \(gesture.rawValue) skipped without a window to activate under the cursor")
                return
            }
        }
    }

    private func run(_ step: ActionStep) -> Bool {
        do throws(ActionFailure) {
            switch step {
            case .activateWindowUnderCursor:
                return windows.activateWindowUnderCursor()
            case .postKeys(let combination):
                input.postKeys(combination)
            case .postMediaKey(let mediaKey):
                input.postMediaKey(mediaKey)
            case .postClick(let click):
                input.postClick(click)
            case .toggleFullScreen(let target, let fallback):
                if !windows.toggleFullScreen(target), let fallback {
                    input.postKeys(fallback)
                }
            case .minimize(let target):
                windows.minimize(target)
            case .zoom(let target):
                windows.zoom(target)
            case .place(let placement, let target):
                windows.place(placement, target)
            case .restorePlacement(let target):
                windows.restorePlacement(target)
            case .closeAllWindows(let bundleIdentifier):
                windows.closeAllWindows(ofApplication: bundleIdentifier)
            case .selectTabUnderCursor:
                windows.selectTabUnderCursor()
            case .sendSystemCommand(let command):
                try system.send(command)
            case .launchApplication(let application):
                try system.launchApplication(application)
            case .launchDefaultBrowser:
                try system.launchDefaultBrowser()
            case .openFile(let path):
                try system.openFile(atPath: path)
            case .runScript(let path):
                runScript(atPath: path)
            case .openURL(let address):
                try system.openURL(address)
            case .releaseLeftButton:
                input.postLeftButtonRelease()
            }
        } catch {
            presenter.presentActionFailure(error.message)
        }
        return true
    }

    private func runScript(atPath path: String) {
        Task { [system, presenter] in
            do throws(ActionFailure) {
                try await system.runScript(atPath: path)
            } catch {
                presenter.presentActionFailure(error.message)
            }
        }
    }
}
