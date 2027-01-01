import GestureCore

@MainActor
struct PreviewGestureServices {
    static let safariApplication = ApplicationIdentity(bundleIdentifier: "com.apple.Safari", displayName: "Safari")
    static let previewApplication = ApplicationIdentity(bundleIdentifier: "com.apple.Preview", displayName: "Preview")
    private static let builtInTrackpadID = TouchDeviceID(rawValue: 1)
    private static let builtInTrackpadSurface = TouchSurface(widthMillimeters: 156, heightMillimeters: 96)

    let settingsStore: PreviewSettingsStore
    let runtime: PreviewGestureRuntime
    let permission: PreviewAccessibilityPermission

    init(
        settings: GestureSettings = .defaults,
        runtimeStatus: GestureRuntimeStatus = .initial,
        systemGestureConflicts: [SystemGestureConflict] = [],
        permissionState: AccessibilityPermissionState = .granted
    ) {
        settingsStore = PreviewSettingsStore(settings: settings)
        runtime = PreviewGestureRuntime(status: runtimeStatus, systemGestureConflicts: systemGestureConflicts)
        permission = PreviewAccessibilityPermission(state: permissionState)
    }

    static var sample: PreviewGestureServices {
        var settings = GestureSettings()
        settings.trackpadBindings.global = [
            .oneFixLeftTap: GestureBinding(.builtIn(.previousTab)),
            .oneFixRightTap: GestureBinding(.builtIn(.nextTab)),
            .oneFixOneSlide: GestureBinding(.builtIn(.moveResize)),
            .twoFixIndexDoubleTap: GestureBinding(.builtIn(.refresh)),
            .threeFingerTap: GestureBinding(.builtIn(.middleClick)),
            .fourSwipeUp: GestureBinding(.builtIn(.missionControl), isEnabled: false),
        ]
        settings.characterBindings.global = [
            .b: GestureBinding(.builtIn(.launchBrowser)),
            .f: GestureBinding(.builtIn(.launchFinder)),
            .up: GestureBinding(.builtIn(.copy)),
            .down: GestureBinding(.builtIn(.paste)),
        ]
        settings.trackpadBindings.applications = [
            ApplicationGestureBindings(
                application: safariApplication,
                bindings: [
                    .threeFingerTap: GestureBinding(.builtIn(.openLinkInNewTab)),
                    .oneFixTwoSlideUp: GestureBinding(.builtIn(.reopenClosedTab)),
                    .twoFixMiddleDoubleTap: GestureBinding(.builtIn(.selectTabAboveCursor), isEnabled: false),
                    .fourFingerTap: GestureBinding(.keyboardShortcut(KeyboardShortcut(
                        keyCode: 40,
                        modifiers: [.command, .shift],
                        keyLabel: "K"
                    ))),
                ],
                unassignedGestures: UnassignedGesturesEntry(isEnabled: true)
            ),
            ApplicationGestureBindings(application: previewApplication, bindings: [.twoFixIndexDoubleTap: GestureBinding(.none)]),
        ]
        settings.characterRecognition.isEnabled = true
        let status = GestureRuntimeStatus(
            availability: .available,
            devices: [TrackpadDevice(id: builtInTrackpadID, isBuiltIn: true, surface: builtInTrackpadSurface)],
            isRunning: true,
            isEventTapActive: false,
            lastRecognizedGesture: .trackpad(.oneFixLeftTap)
        )
        return PreviewGestureServices(
            settings: settings,
            runtimeStatus: status,
            systemGestureConflicts: [SystemGestureConflict(systemGesture: .threeFingerTapLookUp, gestures: [.threeFingerTap])],
            permissionState: .notGranted
        )
    }

    var services: GestureServices {
        GestureServices(settings: settingsStore, runtime: runtime, permission: permission)
    }

    func makeLaunchedModel() -> GestureModel {
        let model = GestureModel(services: services)
        model.start()
        return model
    }
}
