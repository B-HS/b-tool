import Foundation
import Security
import CommonCrypto

public protocol PasswordStoring {
    func hasPassword() -> Bool
    func setPassword(_ password: String) throws
    func verify(_ password: String) -> Bool
    func clear() throws
}

public enum PasswordStoreError: Error, Equatable {
    case emptyPassword
    case keychainError(OSStatus)
}

public final class KeychainPasswordStore: PasswordStoring {
    private let service: String
    private let account: String
    private let iterations: Int

    public init(service: String = "com.bhs.btool.lock",
                account: String = "primary",
                iterations: Int = 100_000) {
        self.service = service
        self.account = account
        self.iterations = iterations
    }

    public func hasPassword() -> Bool {
        readVerifier() != nil
    }

    public func setPassword(_ password: String) throws {
        guard !password.isEmpty else { throw PasswordStoreError.emptyPassword }
        let salt = Self.randomBytes(count: 16)
        let hash = Self.pbkdf2(password: password, salt: salt, iterations: iterations, keyLength: 32)
        var verifier = Data()
        verifier.append(UInt8(1))
        verifier.append(salt)
        verifier.append(hash)
        try writeVerifier(verifier)
    }

    public func verify(_ password: String) -> Bool {
        guard let stored = readVerifier(),
              stored.count == 1 + 16 + 32,
              stored[0] == 1 else { return false }
        let salt = stored.subdata(in: 1..<17)
        let expected = stored.subdata(in: 17..<stored.count)
        let computed = Self.pbkdf2(password: password, salt: salt, iterations: iterations, keyLength: 32)
        return Self.constantTimeEquals(expected, computed)
    }

    public func clear() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        if status != errSecSuccess && status != errSecItemNotFound {
            throw PasswordStoreError.keychainError(status)
        }
    }

    private func readVerifier() -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        return data
    }

    private func writeVerifier(_ data: Data) throws {
        let baseQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let updateAttrs: [String: Any] = [
            kSecValueData as String: data
        ]
        var status = SecItemUpdate(baseQuery as CFDictionary, updateAttrs as CFDictionary)
        if status == errSecItemNotFound {
            var addQuery = baseQuery
            addQuery[kSecValueData as String] = data
            addQuery[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            status = SecItemAdd(addQuery as CFDictionary, nil)
        }
        if status != errSecSuccess {
            throw PasswordStoreError.keychainError(status)
        }
    }

    static func randomBytes(count: Int) -> Data {
        var bytes = [UInt8](repeating: 0, count: count)
        let status = SecRandomCopyBytes(kSecRandomDefault, count, &bytes)
        precondition(status == errSecSuccess, "SecRandomCopyBytes failed")
        return Data(bytes)
    }

    static func pbkdf2(password: String, salt: Data, iterations: Int, keyLength: Int) -> Data {
        let passwordBytes = Array(password.utf8)
        let saltBytes = Array(salt)
        var derived = [UInt8](repeating: 0, count: keyLength)
        let result = saltBytes.withUnsafeBufferPointer { saltBuf in
            passwordBytes.withUnsafeBufferPointer { pwBuf in
                CCKeyDerivationPBKDF(
                    CCPBKDFAlgorithm(kCCPBKDF2),
                    pwBuf.baseAddress, passwordBytes.count,
                    saltBuf.baseAddress, saltBytes.count,
                    CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256),
                    UInt32(iterations),
                    &derived, keyLength
                )
            }
        }
        precondition(result == kCCSuccess, "PBKDF2 failed with \(result)")
        return Data(derived)
    }

    static func constantTimeEquals(_ a: Data, _ b: Data) -> Bool {
        guard a.count == b.count else { return false }
        var diff: UInt8 = 0
        for i in 0..<a.count { diff |= a[i] ^ b[i] }
        return diff == 0
    }
}

public final class InMemoryPasswordStore: PasswordStoring {
    private var stored: String?
    public var verifyCallCount = 0

    public init(initial: String? = nil) {
        self.stored = initial
    }

    public func hasPassword() -> Bool { stored != nil }

    public func setPassword(_ password: String) throws {
        guard !password.isEmpty else { throw PasswordStoreError.emptyPassword }
        stored = password
    }

    public func verify(_ password: String) -> Bool {
        verifyCallCount += 1
        guard let stored else { return false }
        return password == stored
    }

    public func clear() throws { stored = nil }
}
