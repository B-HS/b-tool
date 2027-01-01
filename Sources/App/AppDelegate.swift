import AppKit

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private(set) var hub: ToolHub?
    private var statusItem: StatusItemController?
    private var settingsWindow: SettingsWindowController?
    private var rotationWindow: RotationConfirmationWindow?
    private let gestureOverlay = GestureFeedbackOverlay()

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard AppLaunchContext.current == .application else {
            return
        }
        if let runningInstance = Self.otherRunningInstance {
            reopen(runningInstance)
            return
        }
        _ = InterfaceLanguage.atLaunch
        let isLoginItem = Self.isLaunchedAsLoginItem
        let hub = ToolHub.live(presenter: gestureOverlay)
        self.hub = hub
        gestureOverlay.showsStrokes = { [weak hub] in hub?.gestures.settings.characterRecognition.showsStrokes ?? true }
        settingsWindow = SettingsWindowController(hub: hub)
        statusItem = StatusItemController(hub: hub)
        rotationWindow = RotationConfirmationWindow(tool: hub.display)
        hub.onOpenSettings = { [weak self] in
            self?.statusItem?.closePanel()
            self?.settingsWindow?.show()
        }
        hub.display.onConfirmationChange = { [weak self] in
            self?.statusItem?.closePanel()
            self?.rotationWindow?.update()
        }
        hub.launch()
        if hub.needsAccessibility || (!hub.preferences.showsMenuBarIcon && !isLoginItem) {
            hub.openSettings(hub.needsAccessibility ? .permissions : .general)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        hub?.lock.isLocked == true ? .terminateCancel : .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        hub?.shutdown()
    }

    func showSettings() {
        guard let hub else {
            return
        }
        hub.openSettings(hub.route)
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
