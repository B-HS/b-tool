import AppKit
import LockKit
import SwiftUI

@MainActor
final class MultiScreenLockSurface: @preconcurrency LockSurfacing {
    private static let rebuildDelay = Duration.milliseconds(200)

    private let presentationGuard = PresentationGuard()
    private let prompt = LockPromptModel()
    private var windows: [LockWindow] = []
    private var observers: [Task<Void, Never>] = []
    private var rebuildTask: Task<Void, Never>?

    func present(callbacks: LockSurfaceCallbacks) {
        prompt.reset()
        prompt.isBiometricAvailable = callbacks.biometricAvailable
        prompt.onSubmit = callbacks.onSubmitPassword
        prompt.onBiometric = callbacks.onBiometricRequest ?? {}
        presentationGuard.enable()
        SecureInputGuard.enable()
        createWindows()
        observe()
    }

    func dismiss() {
        observers.forEach { $0.cancel() }
        observers = []
        rebuildTask?.cancel()
        rebuildTask = nil
        closeWindows()
        SecureInputGuard.disable()
        presentationGuard.disable()
        prompt.reset()
    }

    func showError(_ error: LockSurfaceError) {
        prompt.show(error)
    }

    func setEmergencyHintVisible(_ visible: Bool) {
        prompt.showsEmergencyHint = visible
    }

    private func createWindows() {
        for (index, screen) in NSScreen.screens.enumerated() {
            let content: NSView = index == 0 ? NSHostingView(rootView: LockPromptView(model: prompt)) : BlackoutView()
            let window = LockWindow(screen: screen, content: content)
            window.orderFrontRegardless()
            windows.append(window)
        }
        reassert()
    }

    private func closeWindows() {
        windows.forEach { window in
            window.orderOut(nil)
            window.close()
        }
        windows = []
    }

    private func observe() {
        observe(NotificationCenter.default, NSApplication.didChangeScreenParametersNotification) { $0.scheduleRebuild() }
        observe(NotificationCenter.default, NSApplication.didResignActiveNotification) { $0.reassert() }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.activeSpaceDidChangeNotification) { $0.reassert() }
        observe(NSWorkspace.shared.notificationCenter, NSWorkspace.sessionDidBecomeActiveNotification) { $0.reassert() }
    }

    private func observe(
        _ center: NotificationCenter,
        _ name: Notification.Name,
        action: @escaping @MainActor (MultiScreenLockSurface) -> Void
    ) {
        observers.append(Task { [weak self] in
            for await _ in center.notifications(named: name).map({ _ in () }) {
                guard let self else {
                    return
                }
                action(self)
            }
        })
    }

    private func scheduleRebuild() {
        rebuildTask?.cancel()
        rebuildTask = Task { [weak self] in
            try? await Task.sleep(for: Self.rebuildDelay)
            guard let self, !Task.isCancelled else {
                return
            }
            self.closeWindows()
            self.createWindows()
        }
    }

    private func reassert() {
        NSApplication.shared.activate(ignoringOtherApps: true)
        windows.forEach { $0.orderFrontRegardless() }
        windows.first?.makeKey()
    }
}
