import Foundation
import GestureCore
import Observation

@MainActor
@Observable
final class GestureModel {
    let runtime: any GestureRuntimeControlling
    let permission: any AccessibilityPermissionControlling

    private let settingsStore: any SettingsPersisting
    private var storedSettings = GestureSettings.defaults
    @ObservationIgnored private var isLoaded = false
    private(set) var isRunning = false
    @ObservationIgnored private var isCalibratingIndexRingDistance = false
    @ObservationIgnored var isSuspended = false {
        didSet {
            if isSuspended != oldValue {
                applySettingsToRuntime()
            }
        }
    }

    init(services: GestureServices) {
        settingsStore = services.settings
        runtime = services.runtime
        permission = services.permission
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
            guard isLoaded else {
                return
            }
            settingsStore.save(newValue)
            applySettingsToRuntime()
        }
    }

    var activityStatus: GestureActivityStatus {
        GestureActivityStatus(
            isRunning: isRunning,
            settings: settings,
            runtimeStatus: runtime.status,
            permissionState: permission.state
        )
    }

    func load() {
        guard !isLoaded else {
            return
        }
        isLoaded = true
        storedSettings = settingsStore.load()
        storedSettings.isEnabled = true
    }

    func start() {
        guard !isRunning else {
            return
        }
        load()
        isRunning = true
        permission.refresh()
        runtime.start(with: appliedSettings)
    }

    func stop() {
        guard isRunning else {
            return
        }
        isRunning = false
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

    private var appliedSettings: GestureSettings {
        var settings = storedSettings
        if isCalibratingIndexRingDistance || isSuspended {
            settings.isEnabled = false
        }
        return settings
    }

    private func applySettingsToRuntime() {
        if isRunning {
            runtime.apply(appliedSettings)
        }
    }
}
