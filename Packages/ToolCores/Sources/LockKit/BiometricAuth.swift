import Foundation

public protocol BiometricAuthenticating: AnyObject {
    var isAvailable: Bool { get }
    func authenticate(reason: String, completion: @escaping (Bool) -> Void)
}

public final class MockBiometricAuth: BiometricAuthenticating {
    public var isAvailable: Bool
    public var shouldSucceed: Bool
    public var simulateDelay: TimeInterval
    public private(set) var authenticateCallCount = 0
    public private(set) var lastReason: String?

    public init(isAvailable: Bool = true,
                shouldSucceed: Bool = true,
                simulateDelay: TimeInterval = 0) {
        self.isAvailable = isAvailable
        self.shouldSucceed = shouldSucceed
        self.simulateDelay = simulateDelay
    }

    public func authenticate(reason: String, completion: @escaping (Bool) -> Void) {
        authenticateCallCount += 1
        lastReason = reason
        let result = shouldSucceed
        if simulateDelay > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + simulateDelay) {
                completion(result)
            }
        } else {
            completion(result)
        }
    }
}
