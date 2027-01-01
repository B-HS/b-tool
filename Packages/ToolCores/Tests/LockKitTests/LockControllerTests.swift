import XCTest
@testable import LockKit

final class LockControllerTests: XCTestCase {
    var passwords: InMemoryPasswordStore!
    var sleeper: MockSleepAsserter!
    var hotkeys: MockHotkeyManager!
    var surface: MockLockSurface!
    var logger: InMemoryLogger!
    var biometric: MockBiometricAuth!
    var controller: LockController!

    override func setUp() {
        super.setUp()
        passwords = InMemoryPasswordStore()
        sleeper = MockSleepAsserter()
        hotkeys = MockHotkeyManager()
        surface = MockLockSurface()
        logger = InMemoryLogger()
        biometric = MockBiometricAuth(isAvailable: false)
        controller = LockController(
            passwordStore: passwords,
            sleepAsserter: sleeper,
            hotkeyManager: hotkeys,
            surface: surface,
            logger: logger,
            biometricAuth: biometric,
            emergencyCombo: .emergencyUnlock
        )
    }

    override func tearDown() {
        controller = nil
        super.tearDown()
    }

    func test_initialStateIsIdle() {
        XCTAssertEqual(controller.state, .idle)
    }

    func test_lockRefusedWithoutPassword() {
        XCTAssertThrowsError(try controller.lock()) { err in
            XCTAssertEqual(err as? LockError, .noPassword)
        }
        XCTAssertEqual(controller.state, .idle)
        XCTAssertFalse(sleeper.isAsserted)
        XCTAssertFalse(surface.isPresented)
        XCTAssertFalse(hotkeys.isRegistered(id: "screenlock.emergency"))
    }

    func test_lockSucceedsWhenPasswordIsSet() throws {
        try passwords.setPassword("pw")
        try controller.lock()
        XCTAssertEqual(controller.state, .locked)
        XCTAssertTrue(sleeper.isAsserted)
        XCTAssertTrue(surface.isPresented)
        XCTAssertTrue(hotkeys.isRegistered(id: "screenlock.emergency"))
    }

    func test_lockTwiceThrows() throws {
        try passwords.setPassword("pw")
        try controller.lock()
        XCTAssertThrowsError(try controller.lock()) { err in
            XCTAssertEqual(err as? LockError, .alreadyLocked)
        }
        XCTAssertEqual(controller.state, .locked)
        XCTAssertEqual(sleeper.assertCount, 1)
        XCTAssertEqual(sleeper.releaseCount, 0)
    }

    func test_correctPasswordUnlocks() throws {
        try passwords.setPassword("right")
        try controller.lock()
        let ok = controller.attemptUnlock(with: "right")
        XCTAssertTrue(ok)
        XCTAssertEqual(controller.state, .idle)
        XCTAssertFalse(sleeper.isAsserted)
        XCTAssertFalse(surface.isPresented)
        XCTAssertFalse(hotkeys.isRegistered(id: "screenlock.emergency"))
    }

    func test_wrongPasswordKeepsLocked() throws {
        try passwords.setPassword("right")
        try controller.lock()
        let ok = controller.attemptUnlock(with: "wrong")
        XCTAssertFalse(ok)
        XCTAssertEqual(controller.state, .locked)
        XCTAssertTrue(sleeper.isAsserted)
        XCTAssertTrue(surface.isPresented)
        XCTAssertFalse(surface.errors.isEmpty)
    }

    func test_unlockIgnoredWhenIdle() {
        XCTAssertFalse(controller.attemptUnlock(with: "anything"))
        XCTAssertEqual(controller.state, .idle)
    }

    func test_emergencyUnlockFromLocked() throws {
        try passwords.setPassword("pw")
        try controller.lock()
        controller.emergencyUnlock(reason: .emergencyHotkey)
        XCTAssertEqual(controller.state, .idle)
        XCTAssertFalse(sleeper.isAsserted)
        XCTAssertFalse(surface.isPresented)
    }

    func test_emergencyHotkeyFiringUnlocks() throws {
        try passwords.setPassword("pw")
        try controller.lock()
        hotkeys.fire(id: "screenlock.emergency")
        XCTAssertEqual(controller.state, .idle)
    }

    func test_emergencyUnlockNoopFromIdle() {
        controller.emergencyUnlock(reason: .emergencyHotkey)
        XCTAssertEqual(controller.state, .idle)
        XCTAssertEqual(sleeper.releaseCount, 0)
    }

    func test_panicUnlocks() throws {
        try passwords.setPassword("pw")
        try controller.lock()
        controller.handlePanic()
        XCTAssertEqual(controller.state, .idle)
        XCTAssertFalse(sleeper.isAsserted)
    }

    func test_panicIgnoredFromIdle() {
        controller.handlePanic()
        XCTAssertEqual(controller.state, .idle)
        XCTAssertEqual(sleeper.releaseCount, 0)
    }

    func test_sleepFailureAbortsCleanly() throws {
        try passwords.setPassword("pw")
        sleeper.shouldFail = true
        XCTAssertThrowsError(try controller.lock()) { err in
            XCTAssertEqual(err as? LockError, .sleepAssertionFailed)
        }
        XCTAssertEqual(controller.state, .idle)
        XCTAssertFalse(sleeper.isAsserted)
        XCTAssertFalse(surface.isPresented)
        XCTAssertFalse(hotkeys.isRegistered(id: "screenlock.emergency"))
    }

    func test_hotkeyFailureRollsBackSleep() throws {
        try passwords.setPassword("pw")
        hotkeys.shouldFail = true
        XCTAssertThrowsError(try controller.lock()) { err in
            XCTAssertEqual(err as? LockError, .hotkeyRegistrationFailed)
        }
        XCTAssertEqual(controller.state, .idle)
        XCTAssertFalse(sleeper.isAsserted)
        XCTAssertEqual(sleeper.releaseCount, 1)
        XCTAssertFalse(surface.isPresented)
    }

    func test_stateTransitionsOnLockUnlock() throws {
        try passwords.setPassword("pw")
        var transitions: [LockState] = []
        controller.onStateChange = { transitions.append($0) }
        try controller.lock()
        XCTAssertEqual(transitions, [.locking, .locked])
        transitions.removeAll()
        _ = controller.attemptUnlock(with: "pw")
        XCTAssertEqual(transitions, [.unlocking, .idle])
    }

    func test_passwordSubmitFromSurface() throws {
        try passwords.setPassword("hello")
        try controller.lock()
        surface.submit("hello")
        XCTAssertEqual(controller.state, .idle)
    }

    func test_surfaceSubmitWrongPasswordDoesNotUnlock() throws {
        try passwords.setPassword("hello")
        try controller.lock()
        surface.submit("bye")
        XCTAssertEqual(controller.state, .locked)
    }

    func test_assertionAndReleaseAreBalanced() throws {
        try passwords.setPassword("pw")
        try controller.lock()
        _ = controller.attemptUnlock(with: "pw")
        XCTAssertEqual(sleeper.assertCount, sleeper.releaseCount)
    }

    func test_onUnlockedCallbackFires() throws {
        try passwords.setPassword("pw")
        var receivedReason: UnlockReason?
        controller.onUnlocked = { receivedReason = $0 }
        try controller.lock()
        _ = controller.attemptUnlock(with: "pw")
        XCTAssertEqual(receivedReason, .password)
    }

    func test_failedAttemptDoesNotLeak() throws {
        try passwords.setPassword("right")
        try controller.lock()
        for _ in 0..<5 { _ = controller.attemptUnlock(with: "wrong") }
        XCTAssertEqual(controller.state, .locked)
        XCTAssertEqual(passwords.verifyCallCount, 5)
        XCTAssertTrue(sleeper.isAsserted)
        _ = controller.attemptUnlock(with: "right")
        XCTAssertEqual(controller.state, .idle)
        XCTAssertFalse(sleeper.isAsserted)
    }

    func test_multipleLockUnlockCycles() throws {
        try passwords.setPassword("pw")
        for _ in 0..<3 {
            try controller.lock()
            XCTAssertEqual(controller.state, .locked)
            _ = controller.attemptUnlock(with: "pw")
            XCTAssertEqual(controller.state, .idle)
        }
        XCTAssertEqual(sleeper.assertCount, 3)
        XCTAssertEqual(sleeper.releaseCount, 3)
        XCTAssertFalse(hotkeys.isRegistered(id: "screenlock.emergency"))
    }

    // MARK: - Emergency hint after 10 fails

    func test_withoutAnEmergencyComboNothingIsRegisteredAndNoHintAppears() throws {
        controller.emergencyCombo = nil
        try passwords.setPassword("pw")
        try controller.lock()
        XCTAssertFalse(hotkeys.isRegistered(id: "screenlock.emergency"))
        for _ in 0...LockController.failedAttemptsToRevealEmergencyHint { controller.attemptUnlock(with: "no") }
        XCTAssertFalse(surface.emergencyHintVisible)
        XCTAssertTrue(controller.attemptUnlock(with: "pw"))
    }

    func test_emergencyHintHiddenByDefault() throws {
        try passwords.setPassword("pw")
        try controller.lock()
        XCTAssertFalse(surface.emergencyHintVisible)
    }

    func test_emergencyHintHiddenBeforeTenFails() throws {
        try passwords.setPassword("pw")
        try controller.lock()
        for _ in 0..<9 {
            _ = controller.attemptUnlock(with: "wrong")
        }
        XCTAssertEqual(controller.failedAttempts, 9)
        XCTAssertFalse(surface.emergencyHintVisible)
    }

    func test_emergencyHintRevealedOnTenthFail() throws {
        try passwords.setPassword("pw")
        try controller.lock()
        for _ in 0..<10 {
            _ = controller.attemptUnlock(with: "wrong")
        }
        XCTAssertEqual(controller.failedAttempts, 10)
        XCTAssertTrue(surface.emergencyHintVisible)
    }

    func test_emergencyHintStaysAfterMoreFails() throws {
        try passwords.setPassword("pw")
        try controller.lock()
        for _ in 0..<15 {
            _ = controller.attemptUnlock(with: "wrong")
        }
        XCTAssertTrue(surface.emergencyHintVisible)
    }

    func test_failedAttemptsResetOnUnlock() throws {
        try passwords.setPassword("pw")
        try controller.lock()
        for _ in 0..<10 { _ = controller.attemptUnlock(with: "wrong") }
        _ = controller.attemptUnlock(with: "pw")
        XCTAssertEqual(controller.failedAttempts, 0)
    }

    func test_failedAttemptsResetOnNewLockSession() throws {
        try passwords.setPassword("pw")
        try controller.lock()
        for _ in 0..<10 { _ = controller.attemptUnlock(with: "wrong") }
        XCTAssertTrue(surface.emergencyHintVisible)
        _ = controller.attemptUnlock(with: "pw")
        try controller.lock()
        XCTAssertEqual(controller.failedAttempts, 0)
        XCTAssertFalse(surface.emergencyHintVisible)
    }

    func test_emergencyHintVisibleResetExplicitlyAtLock() throws {
        try passwords.setPassword("pw")
        surface.setEmergencyHintVisible(true)
        try controller.lock()
        XCTAssertFalse(surface.emergencyHintVisible)
    }

    // MARK: - Biometric unlock

    func test_biometricUnavailableByDefault() throws {
        try passwords.setPassword("pw")
        biometric.isAvailable = false
        try controller.lock()
        XCTAssertFalse(surface.callbacks?.biometricAvailable ?? true)
    }

    func test_biometricFlaggedAvailableWhenSo() throws {
        try passwords.setPassword("pw")
        biometric.isAvailable = true
        try controller.lock()
        XCTAssertTrue(surface.callbacks?.biometricAvailable ?? false)
    }

    func test_biometricSuccessUnlocks() throws {
        try passwords.setPassword("pw")
        biometric.isAvailable = true
        biometric.shouldSucceed = true
        try controller.lock()
        let expectation = self.expectation(description: "biometric")
        controller.attemptBiometricUnlock { ok in
            XCTAssertTrue(ok)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1)
        XCTAssertEqual(controller.state, .idle)
        XCTAssertFalse(sleeper.isAsserted)
    }

    func test_biometricFailureKeepsLocked() throws {
        try passwords.setPassword("pw")
        biometric.isAvailable = true
        biometric.shouldSucceed = false
        try controller.lock()
        let expectation = self.expectation(description: "biometric")
        controller.attemptBiometricUnlock { ok in
            XCTAssertFalse(ok)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1)
        XCTAssertEqual(controller.state, .locked)
        XCTAssertTrue(sleeper.isAsserted)
        XCTAssertFalse(surface.errors.isEmpty)
    }

    func test_biometricIgnoredWhenIdle() {
        biometric.isAvailable = true
        biometric.shouldSucceed = true
        let expectation = self.expectation(description: "biometric")
        controller.attemptBiometricUnlock { ok in
            XCTAssertFalse(ok)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1)
        XCTAssertEqual(controller.state, .idle)
        XCTAssertEqual(biometric.authenticateCallCount, 0)
    }

    func test_biometricIgnoredWhenUnavailable() throws {
        try passwords.setPassword("pw")
        biometric.isAvailable = false
        try controller.lock()
        let expectation = self.expectation(description: "biometric")
        controller.attemptBiometricUnlock { ok in
            XCTAssertFalse(ok)
            expectation.fulfill()
        }
        wait(for: [expectation], timeout: 1)
        XCTAssertEqual(controller.state, .locked)
        XCTAssertEqual(biometric.authenticateCallCount, 0)
    }

    func test_biometricSurfaceCallbackTriggersUnlock() throws {
        try passwords.setPassword("pw")
        biometric.isAvailable = true
        biometric.shouldSucceed = true
        try controller.lock()
        surface.requestBiometric()
        XCTAssertEqual(controller.state, .idle)
    }

    func test_biometricUnlockReasonIsBiometric() throws {
        try passwords.setPassword("pw")
        biometric.isAvailable = true
        biometric.shouldSucceed = true
        var reason: UnlockReason?
        controller.onUnlocked = { reason = $0 }
        try controller.lock()
        let expectation = self.expectation(description: "biometric")
        controller.attemptBiometricUnlock { _ in expectation.fulfill() }
        wait(for: [expectation], timeout: 1)
        XCTAssertEqual(reason, .biometric)
    }

    func test_noBiometricCallbackWhenUnavailable() throws {
        try passwords.setPassword("pw")
        biometric.isAvailable = false
        try controller.lock()
        XCTAssertNil(surface.callbacks?.onBiometricRequest)
    }

    func test_biometricCallbackPresentWhenAvailable() throws {
        try passwords.setPassword("pw")
        biometric.isAvailable = true
        try controller.lock()
        XCTAssertNotNil(surface.callbacks?.onBiometricRequest)
    }

    func test_biometricFailuresDoNotCountTowardEmergencyHint() throws {
        try passwords.setPassword("pw")
        biometric.isAvailable = true
        biometric.shouldSucceed = false
        try controller.lock()
        for _ in 0..<15 {
            let expectation = self.expectation(description: "biometric")
            controller.attemptBiometricUnlock { _ in expectation.fulfill() }
            wait(for: [expectation], timeout: 1)
        }
        XCTAssertEqual(controller.failedAttempts, 0)
        XCTAssertFalse(surface.emergencyHintVisible)
    }
}
