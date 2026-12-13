import GestureCore
import XCTest
@testable import FourGesture

@MainActor
final class AppModelTests: XCTestCase {
    private static let measuredDistance = 0.3
    private static let pollInterval = Duration.milliseconds(10)
    private static let pollAttempts = 200

    func testCurrentProcessIsRecognizedAsTestHost() {
        XCTAssertEqual(AppLaunchContext.current, .testHost)
        XCTAssertEqual(AppLaunchContext(environment: [:]), .application)
        XCTAssertEqual(AppLaunchContext(environment: ["XCTestConfigurationFilePath": "/tmp/x"]), .testHost)
    }

    func testTestHostLaunchLoadsAndStartsNothing() {
        let preview = PreviewAppServices()
        let model = AppModel(services: preview.services)

        model.launch(in: .testHost)
        model.settings.isEnabled = false
        model.shutdown()

        XCTAssertEqual(preview.settingsStore.loadCount, 0)
        XCTAssertTrue(preview.settingsStore.savedSettings.isEmpty)
        XCTAssertEqual(preview.settingsStore.flushCount, 0)
        XCTAssertNil(preview.runtime.startedSettings)
        XCTAssertTrue(preview.runtime.appliedSettings.isEmpty)
        XCTAssertEqual(preview.runtime.stopCount, 0)
        XCTAssertEqual(preview.permission.refreshCount, 0)
        XCTAssertEqual(preview.launchAtLogin.refreshCount, 0)
    }

    func testLaunchLoadsSettingsRefreshesServicesAndStartsRuntimeOnce() {
        var stored = GestureSettings.defaults
        stored.isTrackpadEnabled = false
        let preview = PreviewAppServices(settings: stored)
        let model = AppModel(services: preview.services)

        model.launch(in: .application)
        model.launch(in: .application)

        XCTAssertEqual(model.settings, stored)
        XCTAssertEqual(preview.settingsStore.loadCount, 1)
        XCTAssertEqual(preview.runtime.startedSettings, stored)
        XCTAssertEqual(preview.permission.refreshCount, 1)
        XCTAssertEqual(preview.launchAtLogin.refreshCount, 1)
    }

    func testSettingsChangeIsSavedAndAppliedAfterLaunch() {
        let preview = PreviewAppServices()
        let model = preview.makeLaunchedModel()

        model.settings.recognition.handedness = .left
        model.settings.recognition.handedness = .left

        XCTAssertEqual(preview.settingsStore.savedSettings, [model.settings])
        XCTAssertEqual(preview.runtime.appliedSettings, [model.settings])
        XCTAssertEqual(model.settings.recognition.handedness, .left)
    }

    func testImportedPresetReplacesOnlyTheBindingsAndIsSavedAndApplied() {
        var stored = GestureSettings.defaults
        stored.recognition.handedness = .left
        stored.characterRecognition.isEnabled = true
        stored.preferences.showsMenuBarIcon = false
        stored.trackpadBindings.global[.threeFingerTap] = GestureBinding(.builtIn(.middleClick))
        let preview = PreviewAppServices(settings: stored)
        let model = preview.makeLaunchedModel()
        let preset = GestureBindingPreset(characterBindings: GestureBindingTable(global: [.up: GestureBinding(.builtIn(.copy))]))

        model.settings.bindingPreset = preset

        var expected = stored
        expected.trackpadBindings = GestureBindingTable()
        expected.characterBindings = preset.characterBindings
        XCTAssertEqual(model.settings, expected)
        XCTAssertEqual(preview.settingsStore.savedSettings, [expected])
        XCTAssertEqual(preview.runtime.appliedSettings, [expected])
    }

    func testCalibrationAppliesAnUnsavedCopyWithRecognitionOff() {
        let preview = PreviewAppServices()
        let model = preview.makeLaunchedModel()

        model.beginIndexRingDistanceCalibration()
        XCTAssertEqual(preview.runtime.appliedSettings.last?.isEnabled, false)
        XCTAssertTrue(preview.settingsStore.savedSettings.isEmpty)

        model.endIndexRingDistanceCalibration(measuredDistance: Self.measuredDistance)

        let applied = preview.runtime.appliedSettings.last
        XCTAssertEqual(applied?.isEnabled, true)
        XCTAssertEqual(applied?.recognition.indexRingDistance, Self.measuredDistance)
        XCTAssertEqual(preview.settingsStore.savedSettings.last?.recognition.indexRingDistance, Self.measuredDistance)
        XCTAssertEqual(preview.settingsStore.savedSettings.last?.isEnabled, true)
    }

    func testCancelledCalibrationRestoresTheSavedSettings() {
        let preview = PreviewAppServices()
        let model = preview.makeLaunchedModel()

        model.beginIndexRingDistanceCalibration()
        model.endIndexRingDistanceCalibration(measuredDistance: nil)

        XCTAssertEqual(preview.runtime.appliedSettings.last, model.settings)
        XCTAssertTrue(preview.settingsStore.savedSettings.isEmpty)
    }

    func testSettingsWindowOpensAfterLaunchWithoutAccessibilityPermission() {
        let unlaunched = AppModel(services: PreviewAppServices(permissionState: .notGranted).services)
        let model = PreviewAppServices(permissionState: .notGranted).makeLaunchedModel()

        XCTAssertFalse(unlaunched.needsSettingsWindowAfterLaunch(isLaunchedAsLoginItem: false))
        XCTAssertTrue(model.needsSettingsWindowAfterLaunch(isLaunchedAsLoginItem: false))
        XCTAssertTrue(model.needsSettingsWindowAfterLaunch(isLaunchedAsLoginItem: true))
    }

    func testSettingsWindowOpensAfterAUserLaunchWhileTheMenuBarIconIsHidden() {
        var hiddenIcon = GestureSettings.defaults
        hiddenIcon.preferences.showsMenuBarIcon = false
        let visibleIconModel = PreviewAppServices().makeLaunchedModel()
        let hiddenIconModel = PreviewAppServices(settings: hiddenIcon).makeLaunchedModel()

        XCTAssertFalse(visibleIconModel.needsSettingsWindowAfterLaunch(isLaunchedAsLoginItem: false))
        XCTAssertTrue(hiddenIconModel.needsSettingsWindowAfterLaunch(isLaunchedAsLoginItem: false))
        XCTAssertFalse(hiddenIconModel.needsSettingsWindowAfterLaunch(isLaunchedAsLoginItem: true))
    }

    func testShutdownStopsRuntimeAndFlushesSettings() {
        let preview = PreviewAppServices()
        let model = preview.makeLaunchedModel()

        model.shutdown()

        XCTAssertEqual(preview.runtime.stopCount, 1)
        XCTAssertEqual(preview.settingsStore.flushCount, 1)
    }

    func testLaunchAtLoginStateIsMirroredIntoPreferences() async {
        let preview = PreviewAppServices(launchAtLoginState: .requiresApproval)
        let model = preview.makeLaunchedModel()

        await waitUntil { model.settings.preferences.launchAtLogin }
        XCTAssertTrue(model.settings.preferences.launchAtLogin)
        XCTAssertEqual(preview.settingsStore.savedSettings.last?.preferences.launchAtLogin, true)

        preview.launchAtLogin.setEnabled(false)

        await waitUntil { !model.settings.preferences.launchAtLogin }
        XCTAssertFalse(model.settings.preferences.launchAtLogin)
        XCTAssertEqual(preview.settingsStore.savedSettings.last?.preferences.launchAtLogin, false)
    }

    func testActivityStatusCombinesSettingsRuntimeAndPermission() {
        let preview = PreviewAppServices(permissionState: .notGranted)
        let model = preview.makeLaunchedModel()
        preview.runtime.status.availability = .available

        XCTAssertEqual(model.activityStatus, .accessibilityRequired)

        preview.permission.state = .granted
        XCTAssertEqual(model.activityStatus, .active)

        model.settings.isEnabled = false
        XCTAssertEqual(model.activityStatus, .turnedOff)
    }

    private func waitUntil(_ condition: @MainActor () -> Bool) async {
        for _ in 0..<Self.pollAttempts where !condition() {
            try? await Task.sleep(for: Self.pollInterval)
        }
    }
}
