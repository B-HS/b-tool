import Observation

@MainActor
@Observable
final class PreviewLaunchAtLogin: LaunchAtLoginControlling {
    var state: LaunchAtLoginState
    let lastErrorMessage: String? = nil
    private(set) var refreshCount = 0

    init(state: LaunchAtLoginState) {
        self.state = state
    }

    func setEnabled(_ isEnabled: Bool) {
        state = isEnabled ? .enabled : .notRegistered
    }

    func refresh() {
        refreshCount += 1
    }

    func openSystemSettings() {}
}
