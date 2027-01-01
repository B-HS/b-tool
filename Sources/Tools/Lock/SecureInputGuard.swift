import Carbon

@MainActor
enum SecureInputGuard {
    private static var enabledCount = 0

    static func enable() {
        if enabledCount == 0 {
            EnableSecureEventInput()
        }
        enabledCount += 1
    }

    static func disable() {
        guard enabledCount > 0 else { return }
        enabledCount -= 1
        if enabledCount == 0 {
            DisableSecureEventInput()
        }
    }
}
