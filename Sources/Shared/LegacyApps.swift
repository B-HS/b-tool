import AppKit
import Observation

struct LegacyApp: Hashable, Identifiable {
    let bundleIdentifier: String
    let name: String

    var id: String { bundleIdentifier }

    static let all = [
        LegacyApp(bundleIdentifier: "com.bhs.fourgesture", name: "FourGesture"),
        LegacyApp(bundleIdentifier: "com.bhs.vslight", name: "VSLight"),
        LegacyApp(bundleIdentifier: "com.hyunseokbyun.indou", name: "Indou"),
        LegacyApp(bundleIdentifier: "com.hyunseokbyun.cursorspotlight", name: "Where is my cursor"),
        LegacyApp(bundleIdentifier: "net.gumyo.usager", name: "Usager"),
        LegacyApp(bundleIdentifier: "com.gkn.screenlock", name: "ScreenLock"),
        LegacyApp(bundleIdentifier: "dev.rotator.menubar", name: "Rotator"),
    ]
}

@MainActor
@Observable
final class LegacyAppMonitor {
    private(set) var running: [LegacyApp] = []
    @ObservationIgnored private var tasks: [Task<Void, Never>] = []

    func start() {
        guard tasks.isEmpty else {
            return
        }
        refresh()
        let center = NSWorkspace.shared.notificationCenter
        tasks = [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification].map { name in
            Task { [weak self] in
                for await _ in center.notifications(named: name).map({ _ in () }) {
                    self?.refresh()
                }
            }
        }
    }

    func stop() {
        for task in tasks {
            task.cancel()
        }
        tasks = []
    }

    func quitAll() {
        for app in running {
            for instance in NSRunningApplication.runningApplications(withBundleIdentifier: app.bundleIdentifier) {
                instance.terminate()
            }
        }
    }

    private func refresh() {
        let current = LegacyApp.all.filter {
            !NSRunningApplication.runningApplications(withBundleIdentifier: $0.bundleIdentifier).isEmpty
        }
        if running != current {
            running = current
        }
    }
}
