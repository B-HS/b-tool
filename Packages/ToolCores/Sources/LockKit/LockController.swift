import Foundation

public enum LockState: Equatable {
    case idle
    case locking
    case locked
    case unlocking
    case errored(String)
}

public enum LockError: Error, Equatable {
    case noPassword
    case alreadyLocked
    case notLocked
    case sleepAssertionFailed
    case hotkeyRegistrationFailed
}

public enum UnlockReason: String, Equatable {
    case password
    case biometric
    case emergencyHotkey
    case userHotkey
    case panic
}

public final class LockController {
    public private(set) var state: LockState = .idle {
        didSet { onStateChange?(state) }
    }
    public var onStateChange: ((LockState) -> Void)?
    public var onUnlocked: ((UnlockReason) -> Void)?

    private let passwordStore: PasswordStoring
    private let sleepAsserter: SleepAsserting
    private let hotkeyManager: HotkeyManaging
    private let surface: LockSurfacing
    private let logger: Logging
    private let biometricAuth: BiometricAuthenticating?
    /// Unlocks without the password. `nil` means there is no such shortcut.
    public var emergencyCombo: HotkeyCombo?

    private let emergencyID = "screenlock.emergency"

    public static let failedAttemptsToRevealEmergencyHint = 10
    public private(set) var failedAttempts: Int = 0

    public init(passwordStore: PasswordStoring,
                sleepAsserter: SleepAsserting,
                hotkeyManager: HotkeyManaging,
                surface: LockSurfacing,
                logger: Logging,
                biometricAuth: BiometricAuthenticating? = nil,
                emergencyCombo: HotkeyCombo? = nil) {
        self.passwordStore = passwordStore
        self.sleepAsserter = sleepAsserter
        self.hotkeyManager = hotkeyManager
        self.surface = surface
        self.logger = logger
        self.biometricAuth = biometricAuth
        self.emergencyCombo = emergencyCombo
    }

    public var biometricAvailable: Bool {
        biometricAuth?.isAvailable ?? false
    }

    public func lock() throws {
        switch state {
        case .locked, .locking, .unlocking:
            throw LockError.alreadyLocked
        case .errored, .idle:
            break
        }
        guard passwordStore.hasPassword() else {
            logger.log("Lock refused: no password set")
            throw LockError.noPassword
        }
        state = .locking
        do {
            try sleepAsserter.assertNoSleep(reason: "b-tool screen lock")
        } catch {
            logger.log("Sleep assertion failed: \(error). Aborting lock.")
            state = .idle
            throw LockError.sleepAssertionFailed
        }
        do {
            if let emergencyCombo {
                try hotkeyManager.register(emergencyCombo, id: emergencyID) { [weak self] in
                    self?.emergencyUnlock(reason: .emergencyHotkey)
                }
            }
        } catch {
            logger.log("Emergency hotkey registration failed: \(error). Rolling back.")
            sleepAsserter.release()
            state = .idle
            throw LockError.hotkeyRegistrationFailed
        }
        let bioAvailable = biometricAvailable
        let callbacks = LockSurfaceCallbacks(
            onSubmitPassword: { [weak self] password in
                self?.attemptUnlock(with: password)
            },
            onBiometricRequest: bioAvailable ? { [weak self] in
                self?.attemptBiometricUnlock()
            } : nil,
            biometricAvailable: bioAvailable
        )
        surface.present(callbacks: callbacks)
        failedAttempts = 0
        surface.setEmergencyHintVisible(false)
        state = .locked
        logger.log("Locked (biometric available: \(bioAvailable))")
    }

    @discardableResult
    public func attemptUnlock(with password: String) -> Bool {
        guard state == .locked else { return false }
        if passwordStore.verify(password) {
            performUnlock(reason: .password)
            return true
        }
        failedAttempts += 1
        surface.showError(.wrongPassword)
        logger.log("Failed unlock attempt #\(failedAttempts)")
        if emergencyCombo != nil, failedAttempts == Self.failedAttemptsToRevealEmergencyHint {
            surface.setEmergencyHintVisible(true)
            logger.log("Emergency hint revealed after \(failedAttempts) failures")
        }
        return false
    }

    public func attemptBiometricUnlock(completion: ((Bool) -> Void)? = nil) {
        guard state == .locked else {
            completion?(false)
            return
        }
        guard let biometricAuth, biometricAuth.isAvailable else {
            logger.log("Biometric unlock requested but unavailable")
            completion?(false)
            return
        }
        biometricAuth.authenticate(reason: String(localized: "화면 잠금을 해제합니다.")) { [weak self] success in
            guard let self else { completion?(false); return }
            guard self.state == .locked else {
                completion?(false)
                return
            }
            if success {
                self.performUnlock(reason: .biometric)
                completion?(true)
            } else {
                self.surface.showError(.biometricFailed)
                self.logger.log("Biometric unlock failed")
                completion?(false)
            }
        }
    }

    public func emergencyUnlock(reason: UnlockReason) {
        guard canEmergencyUnlock else {
            logger.log("Emergency unlock ignored in state \(state)")
            return
        }
        performUnlock(reason: reason)
    }

    public func handlePanic() {
        logger.log("Panic triggered in state \(state)")
        switch state {
        case .locked, .locking, .errored:
            performUnlock(reason: .panic)
        case .idle, .unlocking:
            break
        }
    }

    private var canEmergencyUnlock: Bool {
        switch state {
        case .locked, .errored, .locking: return true
        case .idle, .unlocking: return false
        }
    }

    private func performUnlock(reason: UnlockReason) {
        state = .unlocking
        surface.dismiss()
        hotkeyManager.unregister(id: emergencyID)
        sleepAsserter.release()
        failedAttempts = 0
        state = .idle
        logger.log("Unlocked: \(reason.rawValue)")
        onUnlocked?(reason)
    }
}
