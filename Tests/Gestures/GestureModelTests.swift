import GestureCore
import XCTest
@testable import BTool

@MainActor
final class GestureModelTests: XCTestCase {
    private static let measuredDistance = 0.3

    func testCurrentProcessIsRecognizedAsTestHost() {
        XCTAssertEqual(AppLaunchContext.current, .testHost)
        XCTAssertEqual(AppLaunchContext(environment: [:]), .application)
        XCTAssertEqual(AppLaunchContext(environment: ["XCTestConfigurationFilePath": "/tmp/x"]), .testHost)
    }

    func testStartLoadsSettingsAndStartsRuntimeOnce() {
        var stored = GestureSettings.defaults
        stored.isTrackpadEnabled = false
        let preview = PreviewGestureServices(settings: stored)
        let model = GestureModel(services: preview.services)

        model.start()
        model.start()

        XCTAssertEqual(model.settings, stored)
        XCTAssertEqual(preview.settingsStore.loadCount, 1)
        XCTAssertEqual(preview.runtime.startedSettings, stored)
        XCTAssertEqual(preview.permission.refreshCount, 1)
    }

    func testSettingsChangedWhileStoppedAreSavedButNotApplied() {
        let preview = PreviewGestureServices()
        let model = GestureModel(services: preview.services)
        model.load()

        model.settings.recognition.handedness = .left

        XCTAssertEqual(preview.settingsStore.savedSettings, [model.settings])
        XCTAssertNil(preview.runtime.startedSettings)
        XCTAssertTrue(preview.runtime.appliedSettings.isEmpty)
    }

    func testSuspensionTurnsRecognitionOffWithoutSaving() {
        let preview = PreviewGestureServices()
        let model = preview.makeLaunchedModel()

        model.isSuspended = true
        XCTAssertEqual(preview.runtime.appliedSettings.last?.isEnabled, false)
        model.isSuspended = false

        XCTAssertEqual(preview.runtime.appliedSettings.last, model.settings)
        XCTAssertTrue(preview.settingsStore.savedSettings.isEmpty)
    }

    func testSettingsChangeIsSavedAndAppliedAfterLaunch() {
        let preview = PreviewGestureServices()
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
        let preview = PreviewGestureServices(settings: stored)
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
        let preview = PreviewGestureServices()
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
        let preview = PreviewGestureServices()
        let model = preview.makeLaunchedModel()

        model.beginIndexRingDistanceCalibration()
        model.endIndexRingDistanceCalibration(measuredDistance: nil)

        XCTAssertEqual(preview.runtime.appliedSettings.last, model.settings)
        XCTAssertTrue(preview.settingsStore.savedSettings.isEmpty)
    }

    func testStopStopsRuntimeAndFlushesSettings() {
        let preview = PreviewGestureServices()
        let model = preview.makeLaunchedModel()

        model.stop()

        XCTAssertEqual(preview.runtime.stopCount, 1)
        XCTAssertEqual(preview.settingsStore.flushCount, 1)
    }

    func testActivityStatusCombinesSettingsRuntimeAndPermission() {
        let preview = PreviewGestureServices(permissionState: .notGranted)
        let model = preview.makeLaunchedModel()
        preview.runtime.status.availability = .available

        XCTAssertEqual(model.activityStatus, .accessibilityRequired)

        preview.permission.state = .granted
        XCTAssertEqual(model.activityStatus, .active)

        model.stop()
        XCTAssertEqual(model.activityStatus, .turnedOff)
    }
}
