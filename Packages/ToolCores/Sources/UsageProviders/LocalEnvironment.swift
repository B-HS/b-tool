import Foundation
import Security
import UsageCore

public struct KeychainQuery: Hashable, Sendable {
  public let service: String
  public let account: String?

  public init(service: String, account: String? = nil) {
    self.service = service
    self.account = account
  }
}

public struct LocalEnvironment: Sendable {
  public var homeDirectory: @Sendable () -> String
  public var userName: @Sendable () -> String
  public var readFile: @Sendable (String) throws -> Data
  public var readKeychainData: @Sendable (KeychainQuery) throws -> Data?

  public init(
    homeDirectory: @escaping @Sendable () -> String = { NSHomeDirectory() },
    userName: @escaping @Sendable () -> String = { NSUserName() },
    readFile: @escaping @Sendable (String) throws -> Data = { path in
      try Data(contentsOf: URL(fileURLWithPath: path))
    },
    readKeychainData: @escaping @Sendable (KeychainQuery) throws -> Data? = { query in
      try KeychainAccess.readData(query)
    }
  ) {
    self.homeDirectory = homeDirectory
    self.userName = userName
    self.readFile = readFile
    self.readKeychainData = readKeychainData
  }

  public static var live: LocalEnvironment {
    LocalEnvironment()
  }

  public func resolvePath(_ path: String) -> String {
    let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
    if trimmed == "~" { return homeDirectory() }
    if trimmed.hasPrefix("~/") {
      return homeDirectory() + "/" + trimmed.dropFirst(2)
    }
    return trimmed
  }
}

public struct KeychainError: Error, Equatable, Sendable, LocalizedError {
  public let status: OSStatus

  public init(status: OSStatus) {
    self.status = status
  }

  public var message: String {
    (SecCopyErrorMessageString(status, nil) as String?) ?? "OSStatus \(status)"
  }

  public var errorDescription: String? {
    String(localized: "Keychain 오류 (\(status)): \(message)")
  }
}

public enum KeychainAccess {
  public static func readData(_ query: KeychainQuery) throws -> Data? {
    var dictionary: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: query.service,
      kSecReturnData as String: true,
      kSecMatchLimit as String: kSecMatchLimitOne,
    ]
    if let account = query.account {
      dictionary[kSecAttrAccount as String] = account
    }
    var result: CFTypeRef?
    let status = SecItemCopyMatching(dictionary as CFDictionary, &result)
    switch status {
    case errSecSuccess:
      return result as? Data
    case errSecItemNotFound:
      return nil
    default:
      throw KeychainError(status: status)
    }
  }
}

/// 앱이 등록한 계정의 비밀값을 macOS Keychain 항목 하나(JSON)에 저장한다.
public final class KeychainCredentialStore: CredentialStoring, @unchecked Sendable {
  public let service: String
  private let lock = NSLock()

  public init(service: String = "net.gumyo.usager.credentials") {
    self.service = service
  }

  public func loadCredentials(for accountID: AccountID) throws -> AccountCredentials {
    lock.lock()
    defer { lock.unlock() }
    return try loadUnlocked(for: accountID)
  }

  public func saveCredentials(_ credentials: AccountCredentials, for accountID: AccountID) throws {
    lock.lock()
    defer { lock.unlock() }
    try saveUnlocked(credentials, for: accountID)
  }

  public func deleteCredentials(for accountID: AccountID) throws {
    lock.lock()
    defer { lock.unlock() }
    try deleteUnlocked(for: accountID)
  }

  public func compareAndSaveCredentials(
    _ updated: AccountCredentials,
    ifCurrent previous: AccountCredentials,
    for accountID: AccountID
  ) throws -> Bool {
    lock.lock()
    defer { lock.unlock() }
    let current = try loadUnlocked(for: accountID)
    guard current == previous else { return false }
    try saveUnlocked(updated, for: accountID)
    return true
  }

  private func loadUnlocked(for accountID: AccountID) throws -> AccountCredentials {
    guard let data = try KeychainAccess.readData(KeychainQuery(service: service, account: accountID.description)) else {
      return AccountCredentials()
    }
    do {
      let values = try JSONDecoder().decode([String: String].self, from: data)
      return AccountCredentials(values)
    } catch {
      throw UsageProviderError.configuration(String(localized: "저장된 자격 증명을 읽지 못했습니다: \(error.localizedDescription)"))
    }
  }

  private func saveUnlocked(_ credentials: AccountCredentials, for accountID: AccountID) throws {
    var values: [String: String] = [:]
    for key in credentials.keys {
      if let value = credentials[key] {
        values[key] = value
      }
    }
    let data: Data
    if values.isEmpty {
      data = Data("{}".utf8)
    } else {
      data = try JSONEncoder().encode(values)
    }

    let baseQuery: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: accountID.description,
    ]
    let updateAttributes: [String: Any] = [kSecValueData as String: data]
    let updateStatus = SecItemUpdate(baseQuery as CFDictionary, updateAttributes as CFDictionary)
    if updateStatus == errSecSuccess {
      return
    }
    guard updateStatus == errSecItemNotFound else {
      throw KeychainError(status: updateStatus)
    }
    var addQuery = baseQuery
    addQuery[kSecValueData as String] = data
    addQuery[kSecAttrLabel as String] = "Usager account credential"
    let addStatus = SecItemAdd(addQuery as CFDictionary, nil)
    guard addStatus == errSecSuccess else {
      throw KeychainError(status: addStatus)
    }
  }

  private func deleteUnlocked(for accountID: AccountID) throws {
    let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
      kSecAttrAccount as String: accountID.description,
    ]
    let status = SecItemDelete(query as CFDictionary)
    guard status == errSecSuccess || status == errSecItemNotFound else {
      throw KeychainError(status: status)
    }
  }
}
