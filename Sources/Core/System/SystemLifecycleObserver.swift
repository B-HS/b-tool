import AppKit
import Foundation

enum SystemLifecycleEvent: Sendable {
    case willSleep
    case didWake
    case sessionDidResignActive
    case sessionDidBecomeActive
    case applicationDidBecomeActive
    case frontmostApplicationDidChange
}

@MainActor
final class SystemLifecycleObserver {
    private var tasks: [Task<Void, Never>] = []

    func start(_ handle: @escaping @MainActor (SystemLifecycleEvent) -> Void) {
        guard tasks.isEmpty else {
            return
        }
        let workspaceCenter = NSWorkspace.shared.notificationCenter
        let observations: [(NotificationCenter, Notification.Name, SystemLifecycleEvent)] = [
            (workspaceCenter, NSWorkspace.willSleepNotification, .willSleep),
            (workspaceCenter, NSWorkspace.didWakeNotification, .didWake),
            (workspaceCenter, NSWorkspace.screensDidWakeNotification, .didWake),
            (workspaceCenter, NSWorkspace.sessionDidResignActiveNotification, .sessionDidResignActive),
            (workspaceCenter, NSWorkspace.sessionDidBecomeActiveNotification, .sessionDidBecomeActive),
            (workspaceCenter, NSWorkspace.didActivateApplicationNotification, .frontmostApplicationDidChange),
            (NotificationCenter.default, NSApplication.didBecomeActiveNotification, .applicationDidBecomeActive),
        ]
        tasks = observations.map { center, name, event in
            Task { @MainActor in
                for await _ in center.notifications(named: name) {
                    handle(event)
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
}
