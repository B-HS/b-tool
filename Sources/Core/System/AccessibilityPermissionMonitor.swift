import AppKit
import ApplicationServices
import Observation

@MainActor
@Observable
final class AccessibilityPermissionMonitor: AccessibilityPermissionControlling {
    private static let pollInterval = Duration.seconds(1)
    private static let promptOptionKey = "AXTrustedCheckOptionPrompt"
    private static let settingsURL = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
    )

    private(set) var state = AccessibilityPermissionState.notGranted

    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var activationTask: Task<Void, Never>?

    func refresh() {
        updateState()
        observeActivationIfNeeded()
        pollWhileNotGranted()
    }

    func requestAccess() {
        AXIsProcessTrustedWithOptions([Self.promptOptionKey: true] as CFDictionary)
        refresh()
    }

    func openSystemSettings() {
        guard let settingsURL = Self.settingsURL else {
            return
        }
        NSWorkspace.shared.open(settingsURL)
    }

    private func updateState() {
        let current: AccessibilityPermissionState = AXIsProcessTrusted() ? .granted : .notGranted
        if state != current {
            state = current
        }
    }

    private func pollWhileNotGranted() {
        guard state == .notGranted, pollTask == nil else {
            return
        }
        pollTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.pollInterval)
                guard let self else {
                    return
                }
                self.updateState()
                if self.state == .granted {
                    self.pollTask = nil
                    return
                }
            }
        }
    }

    private func observeActivationIfNeeded() {
        guard activationTask == nil else {
            return
        }
        activationTask = Task { @MainActor [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification) {
                guard let self else {
                    return
                }
                self.refresh()
            }
        }
    }
}
