import Foundation
import Observation
import ServiceManagement

extension LaunchAtLoginState {
    init(status: SMAppService.Status) {
        switch status {
        case .enabled:
            self = .enabled
        case .requiresApproval:
            self = .requiresApproval
        case .notFound:
            self = .notFound
        case .notRegistered:
            self = .notRegistered
        @unknown default:
            self = .notRegistered
        }
    }
}

@MainActor
@Observable
final class LaunchAtLoginController: LaunchAtLoginControlling {
    private static let delayedRefreshInterval = Duration.milliseconds(400)

    private(set) var state: LaunchAtLoginState
    private(set) var lastErrorMessage: String?

    @ObservationIgnored private var delayedRefreshTask: Task<Void, Never>?

    init() {
        state = LaunchAtLoginState(status: SMAppService.mainApp.status)
    }

    func setEnabled(_ isEnabled: Bool) {
        do {
            if isEnabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            refresh()
            if isEnabled, state == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            }
            lastErrorMessage = nil
            scheduleDelayedRefresh()
        } catch {
            refresh()
            lastErrorMessage = String(localized: "로그인 항목을 변경하지 못했습니다.", table: "Core")
                + " \(error.localizedDescription)"
        }
    }

    func refresh() {
        let current = LaunchAtLoginState(status: SMAppService.mainApp.status)
        if state != current {
            state = current
        }
        if current == .enabled || current == .notRegistered, lastErrorMessage != nil {
            lastErrorMessage = nil
        }
    }

    func openSystemSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }

    private func scheduleDelayedRefresh() {
        delayedRefreshTask?.cancel()
        delayedRefreshTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.delayedRefreshInterval)
            guard let self, !Task.isCancelled else {
                return
            }
            self.refresh()
        }
    }
}
