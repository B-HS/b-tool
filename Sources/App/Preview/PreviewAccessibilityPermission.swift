import Observation

@MainActor
@Observable
final class PreviewAccessibilityPermission: AccessibilityPermissionControlling {
    var state: AccessibilityPermissionState
    private(set) var refreshCount = 0

    init(state: AccessibilityPermissionState) {
        self.state = state
    }

    func refresh() {
        refreshCount += 1
    }

    func requestAccess() {}

    func openSystemSettings() {}
}
