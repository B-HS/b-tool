import Foundation

public struct LockSurfaceCallbacks {
    public let onSubmitPassword: (String) -> Void
    public let onBiometricRequest: (() -> Void)?
    public let biometricAvailable: Bool

    public init(onSubmitPassword: @escaping (String) -> Void,
                onBiometricRequest: (() -> Void)? = nil,
                biometricAvailable: Bool = false) {
        self.onSubmitPassword = onSubmitPassword
        self.onBiometricRequest = onBiometricRequest
        self.biometricAvailable = biometricAvailable
    }
}

/// Why an attempt to unlock failed.
public enum LockSurfaceError: Equatable {
    case wrongPassword
    case biometricFailed
}

public protocol LockSurfacing: AnyObject {
    func present(callbacks: LockSurfaceCallbacks)
    func dismiss()
    func showError(_ error: LockSurfaceError)
    func setEmergencyHintVisible(_ visible: Bool)
}

public final class MockLockSurface: LockSurfacing {
    public private(set) var isPresented = false
    public private(set) var callbacks: LockSurfaceCallbacks?
    public var errors: [LockSurfaceError] = []
    public var presentCount = 0
    public var dismissCount = 0
    public private(set) var emergencyHintVisible = false
    public private(set) var emergencyHintToggleCount = 0

    public init() {}

    public func present(callbacks: LockSurfaceCallbacks) {
        isPresented = true
        self.callbacks = callbacks
        presentCount += 1
    }

    public func dismiss() {
        isPresented = false
        callbacks = nil
        dismissCount += 1
    }

    public func showError(_ error: LockSurfaceError) {
        errors.append(error)
    }

    public func setEmergencyHintVisible(_ visible: Bool) {
        emergencyHintVisible = visible
        emergencyHintToggleCount += 1
    }

    public func submit(_ password: String) {
        callbacks?.onSubmitPassword(password)
    }

    public func requestBiometric() {
        callbacks?.onBiometricRequest?()
    }
}
