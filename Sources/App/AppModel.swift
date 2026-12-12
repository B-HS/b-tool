import Foundation
import GestureCore
import Observation

@MainActor
@Observable
final class AppModel {
    let runtime: any GestureRuntimeControlling
    let permission: any AccessibilityPermissionControlling
    let launchAtLogin: any LaunchAtLoginControlling

    private let settingsStore: any SettingsPersisting
    private var storedSettings = GestureSettings.defaults
    @ObservationIgnored private var isLaunched = false
    @ObservationIgnored private var isCalibratingIndexRingDistance = false
    @ObservationIgnored private var launchAtLoginMirrorTask: Task<Void, Never>?

    init(services: AppServices) {
        settingsStore = services.settings
        runtime = services.runtime
        permission = services.permission
        launchAtLogin = services.launchAtLogin
    }

    var settings: GestureSettings {
        get {
            storedSettings
        }
        set {
            guard newValue != storedSettings else {
                return
            }
            storedSettings = newValue
            guard isLaunched else {
                return
            }
            settingsStore.save(newValue)
            applySettingsToRuntime()
        }
    }

    var activityStatus: GestureActivityStatus {
        GestureActivityStatus(settings: settings, runtimeStatus: runtime.status, permissionState: permission.state)
    }

    func launch(in context: AppLaunchContext) {
        guard context == .application, !isLaunched else {
            return
        }
        isLaunched = true
        storedSettings = settingsStore.load()
        permission.refresh()
        launchAtLogin.refresh()
        runtime.start(with: storedSettings)
        mirrorLaunchAtLoginState()
    }

    func needsSettingsWindowAfterLaunch(isLaunchedAsLoginItem: Bool) -> Bool {
        guard isLaunched else {
            return false
        }
        return permission.state == .notGranted || (!settings.preferences.showsMenuBarIcon && !isLaunchedAsLoginItem)
    }

    func shutdown() {
        guard isLaunched else {
            return
        }
        launchAtLoginMirrorTask?.cancel()
        runtime.stop()
        settingsStore.flush()
    }

    func beginIndexRingDistanceCalibration() {
        isCalibratingIndexRingDistance = true
        applySettingsToRuntime()
    }

    func endIndexRingDistanceCalibration(measuredDistance: Double?) {
        isCalibratingIndexRingDistance = false
        applySettingsToRuntime()
        if let measuredDistance {
            settings.recognition.indexRingDistance = measuredDistance
        }
    }

    private func applySettingsToRuntime() {
        guard isLaunched else {
            return
        }
        var appliedSettings = storedSettings
        if isCalibratingIndexRingDistance {
            appliedSettings.isEnabled = false
        }
        runtime.apply(appliedSettings)
    }

    private func mirrorLaunchAtLoginState() {
        launchAtLoginMirrorTask = Task { [weak self] in
            let isOnValues = Observations<Bool, Never>.untilFinished { [weak self] in
                guard let self else {
                    return .finish
                }
                return .next(self.launchAtLogin.state.isOn)
            }
            for await isOn in isOnValues {
                self?.settings.preferences.launchAtLogin = isOn
            }
        }
    }
}
