import AppKit
import GestureCore
import GestureEngine

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model: AppModel
    private lazy var settingsWindow = SettingsWindowController(model: model)

    override init() {
        let overlay = GestureFeedbackOverlay()
        let model = AppModel(services: AppServices(
            settings: JSONSettingsStore(),
            runtime: GestureRuntime(presenter: overlay) { configuration in
                TrackpadGestureRecognizer(configuration: configuration)
            },
            permission: AccessibilityPermissionMonitor(),
            launchAtLogin: LaunchAtLoginController()
        ))
        overlay.showsStrokes = { [weak model] in
            model?.settings.characterRecognition.showsStrokes ?? true
        }
        self.model = model
        super.init()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let context = AppLaunchContext.current
        if context == .application, let runningInstance = Self.otherRunningInstance {
            reopen(runningInstance)
            return
        }
        model.launch(in: context)
        if model.needsSettingsWindowAfterLaunch(isLaunchedAsLoginItem: Self.isLaunchedAsLoginItem) {
            showSettings()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showSettings()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        model.shutdown()
    }

    func showSettings() {
        settingsWindow.show()
    }

    private func reopen(_ runningInstance: NSRunningApplication) {
        guard let bundleURL = runningInstance.bundleURL else {
            NSApplication.shared.terminate(nil)
            return
        }
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: NSWorkspace.OpenConfiguration()) { _, _ in
            Task { @MainActor in
                NSApplication.shared.terminate(nil)
            }
        }
    }

    private static var otherRunningInstance: NSRunningApplication? {
        let ownProcessIdentifier = ProcessInfo.processInfo.processIdentifier
        return Bundle.main.bundleIdentifier.flatMap { bundleIdentifier in
            NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first { application in
                application.processIdentifier != ownProcessIdentifier && !application.isTerminated
            }
        }
    }

    private static var isLaunchedAsLoginItem: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent,
              event.eventID == AEEventID(kAEOpenApplication)
        else {
            return false
        }
        return event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }
}
