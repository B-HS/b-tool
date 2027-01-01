import AppKit
import Observation

@MainActor
@Observable
final class CornersTool {
    enum RelaunchProgress: Equatable {
        case waiting
        case done
        case stillOpen
        case failed
    }

    struct RunningApp: Identifiable, Equatable {
        let id: pid_t
        let name: String
        let bundleURL: URL
    }

    static let radiusChoices: [Double] = [5, 10, 16, 20, 26]
    private static let quitTimeout = Duration.seconds(60)
    private static let quitPollInterval = Duration.milliseconds(200)

    private let setting: WindowCornerSetting
    private(set) var state: WindowCornerSetting.State
    private(set) var didFailToWrite = false
    private(set) var runningApps: [RunningApp] = []
    private(set) var progress: [URL: RelaunchProgress] = [:]
    var selectedApps: Set<pid_t> = []

    init(setting: WindowCornerSetting = WindowCornerSetting()) {
        self.setting = setting
        state = setting.read()
    }

    var isSupported: Bool {
        setting.isSupported
    }

    var isRelaunching: Bool {
        progress.values.contains(.waiting)
    }

    func refresh() {
        state = setting.read()
        runningApps = NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.processIdentifier != ProcessInfo.processInfo.processIdentifier }
            .compactMap { app in
                app.bundleURL.map { RunningApp(id: app.processIdentifier, name: app.localizedName ?? $0.lastPathComponent, bundleURL: $0) }
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        selectedApps.formIntersection(runningApps.map(\.id))
    }

    func apply(radius: Double) {
        finish(isWritten: setting.apply(radius: radius))
    }

    func restoreDefault() {
        finish(isWritten: setting.restoreDefault())
    }

    func relaunchSelectedApps() {
        let apps = runningApps.filter { selectedApps.contains($0.id) }
        selectedApps = []
        progress = [:]
        for app in apps {
            progress[app.bundleURL] = .waiting
            Task {
                progress[app.bundleURL] = await relaunch(app)
                refresh()
            }
        }
    }

    private func finish(isWritten: Bool) {
        didFailToWrite = !isWritten
        progress = [:]
        refresh()
    }

    private func relaunch(_ app: RunningApp) async -> RelaunchProgress {
        guard let instance = NSRunningApplication(processIdentifier: app.id), instance.terminate() else {
            return .failed
        }
        let deadline = ContinuousClock.now + Self.quitTimeout
        while !instance.isTerminated {
            guard ContinuousClock.now < deadline else {
                return .stillOpen
            }
            try? await Task.sleep(for: Self.quitPollInterval)
        }
        let opened = try? await NSWorkspace.shared.openApplication(at: app.bundleURL, configuration: NSWorkspace.OpenConfiguration())
        return opened == nil ? .failed : .done
    }
}
