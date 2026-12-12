import GestureCore
import Observation

@MainActor
@Observable
final class PreviewGestureRuntime: GestureRuntimeControlling {
    var status: GestureRuntimeStatus
    var systemGestureConflicts: [SystemGestureConflict]
    private(set) var startedSettings: GestureSettings?
    private(set) var appliedSettings: [GestureSettings] = []
    private(set) var stopCount = 0

    init(status: GestureRuntimeStatus, systemGestureConflicts: [SystemGestureConflict]) {
        self.status = status
        self.systemGestureConflicts = systemGestureConflicts
    }

    func start(with settings: GestureSettings) {
        startedSettings = settings
        status.isRunning = true
    }

    func apply(_ settings: GestureSettings) {
        appliedSettings.append(settings)
    }

    func stop() {
        stopCount += 1
        status.isRunning = false
    }

    func touchFrames() -> AsyncStream<TouchFrame> {
        AsyncStream { $0.finish() }
    }

    func openTrackpadSettings() {}
}
