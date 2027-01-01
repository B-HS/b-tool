import AppKit
import LockKit
import Observation

@MainActor
@Observable
final class LockTool {
    enum Failure: Equatable {
        case noPassword
        case paused
        case system
    }

    private static let hotkeyID = "lock.start"
    private static let panicNotification = Notification.Name("com.gkn.screenlock.panic")

    private let hotkeys: HotkeyCenter
    private let passwords: any PasswordStoring
    private let store: any SettingsStoring
    private let panic: PanicChecker
    @ObservationIgnored private let controller: LockController
    @ObservationIgnored private var panicTask: Task<Void, Never>?
    @ObservationIgnored var onLockChange: ((Bool) -> Void)?
    @ObservationIgnored var onLockFailure: (() -> Void)?

    private(set) var isRunning = false
    private(set) var isLocked = false
    private(set) var hasPassword: Bool
    private(set) var isPaused = false
    private(set) var shortcut: Shortcut
    private(set) var failure: Failure?

    init(
        hotkeys: HotkeyCenter,
        passwords: any PasswordStoring = KeychainPasswordStore(),
        store: any SettingsStoring = UserDefaultsSettingsStore(),
        panic: PanicChecker = PanicChecker(),
        surface: (any LockSurfacing)? = nil,
        sleepAsserter: any SleepAsserting = IOPMSleepAssertion(),
        biometricAuth: any BiometricAuthenticating = LAContextBiometricAuth()
    ) {
        self.hotkeys = hotkeys
        self.passwords = passwords
        self.store = store
        self.panic = panic
        controller = LockController(
            passwordStore: passwords,
            sleepAsserter: sleepAsserter,
            hotkeyManager: LockHotkeyBridge(hotkeys: hotkeys),
            surface: surface ?? MultiScreenLockSurface(),
            logger: FileLogger(),
            biometricAuth: biometricAuth
        )
        hasPassword = passwords.hasPassword()
        let combo = store.load().lockHotkey
        shortcut = Shortcut(keyCode: combo.keyCode, modifiers: combo.modifiers)
        controller.onStateChange = { [weak self] state in
            MainActor.assumeIsolated {
                self?.update(for: state)
            }
        }
    }

    var emergencyShortcutText: String {
        HotkeyCombo.emergencyUnlock.displayString
    }

    var shortcutFailure: String? {
        hotkeys.failures[Self.hotkeyID]
    }

    func start() {
        guard !isRunning else {
            return
        }
        isRunning = true
        if panic.shouldPanic() {
            panic.consumeSentinel()
            isPaused = true
        }
        applyHotkey()
        panicTask = Task { [weak self] in
            for await _ in DistributedNotificationCenter.default().notifications(named: Self.panicNotification).map({ _ in () }) {
                self?.controller.handlePanic()
            }
        }
    }

    func stop() {
        isRunning = false
        panicTask?.cancel()
        panicTask = nil
        hotkeys.remove(prefix: Self.hotkeyID)
        controller.handlePanic()
    }

    @discardableResult
    func lock() -> Bool {
        guard !isPaused else {
            failure = .paused
            return false
        }
        do {
            try controller.lock()
            failure = nil
            return true
        } catch LockError.noPassword {
            failure = .noPassword
        } catch LockError.alreadyLocked {
            return true
        } catch {
            failure = .system
        }
        return false
    }

    func setPassword(_ password: String) -> Bool {
        let isSaved = (try? passwords.setPassword(password)) != nil
        hasPassword = passwords.hasPassword()
        if hasPassword, failure == .noPassword {
            failure = nil
        }
        return isSaved
    }

    func clearPassword() {
        try? passwords.clear()
        hasPassword = passwords.hasPassword()
    }

    func setShortcut(_ shortcut: Shortcut) {
        self.shortcut = shortcut
        var settings = store.load()
        settings.lockHotkey = HotkeyCombo(keyCode: shortcut.keyCode, modifiers: shortcut.modifiers)
        store.save(settings)
        applyHotkey()
    }

    private func applyHotkey() {
        guard isRunning else {
            return
        }
        hotkeys.assign(shortcut, to: Self.hotkeyID, name: String(localized: Tool.lock.title), onPress: { [weak self] in
            self?.lockFromShortcut()
        })
    }

    private func lockFromShortcut() {
        if !lock() {
            onLockFailure?()
        }
    }

    private func update(for state: LockState) {
        let isLocked = state == .locked || state == .locking
        guard self.isLocked != isLocked else {
            return
        }
        self.isLocked = isLocked
        onLockChange?(isLocked)
    }
}
