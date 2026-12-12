import AppKit
import GestureCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model: AppModel
    private lazy var settingsWindow = SettingsWindowController(model: model)

    override init() {
        let overlay = GestureFeedbackOverlay()
        let model = AppModel(services: AppServices(
            settings: JSONSettingsStore(),
            runtime: GestureRuntime(presenter: overlay) { configuration in
                StubGestureRecognizer(configuration: configuration)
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
        model.launch(in: .current)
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
}
