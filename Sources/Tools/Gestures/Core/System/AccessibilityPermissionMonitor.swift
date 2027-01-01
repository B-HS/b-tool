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

    private static let requestedKey = "hub.didRequestAccessibility"
    private static let resetToolURL = URL(filePath: "/usr/bin/tccutil")

    private(set) var state = AccessibilityPermissionState.notGranted
    private(set) var hasRequestedAccess = UserDefaults.standard.bool(forKey: requestedKey)

    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var activationTask: Task<Void, Never>?

    func refresh() {
        updateState()
        observeActivationIfNeeded()
        pollIfNeeded()
    }

    func requestAccess() {
        AXIsProcessTrustedWithOptions([Self.promptOptionKey: true] as CFDictionary)
        if hasRequestedAccess {
            openSystemSettings()
        }
        hasRequestedAccess = true
        UserDefaults.standard.set(true, forKey: Self.requestedKey)
        refresh()
    }

    func registerAgain() {
        guard let bundleIdentifier = Bundle.main.bundleIdentifier else {
            return
        }
        let reset = Process()
        reset.executableURL = Self.resetToolURL
        reset.arguments = ["reset", "Accessibility", bundleIdentifier]
        reset.terminationHandler = { [weak self] _ in
            Task { @MainActor in
                self?.requestAccess()
            }
        }
        do {
            try reset.run()
        } catch {
            requestAccess()
        }
    }

    private func openSystemSettings() {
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

    private func pollIfNeeded() {
        guard pollTask == nil else {
            return
        }
        pollTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.pollInterval)
                guard let self else {
                    return
                }
                self.updateState()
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
