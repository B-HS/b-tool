import Foundation

public protocol CredentialStoring: Sendable {
  func loadCredentials(for accountID: AccountID) throws -> AccountCredentials
  func saveCredentials(_ credentials: AccountCredentials, for accountID: AccountID) throws
  func deleteCredentials(for accountID: AccountID) throws
  /// 현재 저장값이 previous와 같을 때만 updated를 저장하고 true를 반환한다.
  func compareAndSaveCredentials(
    _ updated: AccountCredentials,
    ifCurrent previous: AccountCredentials,
    for accountID: AccountID
  ) throws -> Bool
}

public extension CredentialStoring {
  func compareAndSaveCredentials(
    _ updated: AccountCredentials,
    ifCurrent previous: AccountCredentials,
    for accountID: AccountID
  ) throws -> Bool {
    let current = try loadCredentials(for: accountID)
    guard current == previous else { return false }
    try saveCredentials(updated, for: accountID)
    return true
  }
}

public protocol AccountMetadataStoring: Sendable {
  func loadAccounts() throws -> [ProviderAccount]
  func saveAccounts(_ accounts: [ProviderAccount]) throws
}

public final class InMemoryCredentialStore: CredentialStoring, @unchecked Sendable {
  private let lock = NSLock()
  private var storage: [AccountID: AccountCredentials] = [:]

  public init(_ initial: [AccountID: AccountCredentials] = [:]) {
    self.storage = initial
  }

  public func loadCredentials(for accountID: AccountID) throws -> AccountCredentials {
    lock.lock()
    defer { lock.unlock() }
    return storage[accountID] ?? AccountCredentials()
  }

  public func saveCredentials(_ credentials: AccountCredentials, for accountID: AccountID) throws {
    lock.lock()
    defer { lock.unlock() }
    storage[accountID] = credentials
  }

  public func deleteCredentials(for accountID: AccountID) throws {
    lock.lock()
    defer { lock.unlock() }
    storage.removeValue(forKey: accountID)
  }

  public func compareAndSaveCredentials(
    _ updated: AccountCredentials,
    ifCurrent previous: AccountCredentials,
    for accountID: AccountID
  ) throws -> Bool {
    lock.lock()
    defer { lock.unlock() }
    let current = storage[accountID] ?? AccountCredentials()
    guard current == previous else { return false }
    storage[accountID] = updated
    return true
  }
}

public enum AccountStoreError: Error, LocalizedError, Equatable, Sendable {
  case invalidFile(String)

  public var errorDescription: String? {
    switch self {
    case .invalidFile(let message):
      return String(localized: "계정 파일을 읽지 못했습니다: \(message)")
    }
  }
}

/// 계정 메타데이터를 JSON 파일로 저장한다. 비밀값은 넣지 않는다.
public final class JSONAccountMetadataStore: AccountMetadataStoring, @unchecked Sendable {
  private struct Envelope: Codable {
    var version: Int
    var accounts: [ProviderAccount]
  }

  private let fileURL: URL
  private let lock = NSLock()

  public init(fileURL: URL) {
    self.fileURL = fileURL
  }

  public static func defaultFileURL() -> URL {
    let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
      ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support", isDirectory: true)
    return base.appendingPathComponent("Usager", isDirectory: true).appendingPathComponent("accounts.json")
  }

  public func loadAccounts() throws -> [ProviderAccount] {
    lock.lock()
    defer { lock.unlock() }
    guard FileManager.default.fileExists(atPath: fileURL.path) else { return [] }
    do {
      let data = try Data(contentsOf: fileURL)
      let decoder = JSONDecoder()
      decoder.dateDecodingStrategy = .iso8601
      let envelope = try decoder.decode(Envelope.self, from: data)
      return envelope.accounts
    } catch {
      throw AccountStoreError.invalidFile(error.localizedDescription)
    }
  }

  public func saveAccounts(_ accounts: [ProviderAccount]) throws {
    lock.lock()
    defer { lock.unlock() }
    let fileManager = FileManager.default
    let directory = fileURL.deletingLastPathComponent()
    try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
    try fileManager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: directory.path)

    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    encoder.dateEncodingStrategy = .iso8601
    let data = try encoder.encode(Envelope(version: 1, accounts: accounts))

    let tempURL = directory.appendingPathComponent(".accounts.json.\(UUID().uuidString).tmp")
    let created = fileManager.createFile(
      atPath: tempURL.path,
      contents: nil,
      attributes: [.posixPermissions: 0o600]
    )
    guard created else {
      throw AccountStoreError.invalidFile(String(localized: "임시 계정 파일을 만들지 못했습니다."))
    }
    do {
      try data.write(to: tempURL, options: [])
      try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tempURL.path)
      if fileManager.fileExists(atPath: fileURL.path) {
        _ = try fileManager.replaceItemAt(fileURL, withItemAt: tempURL)
      } else {
        try fileManager.moveItem(at: tempURL, to: fileURL)
      }
    } catch {
      try? fileManager.removeItem(at: tempURL)
      throw error
    }
  }
}

/// 계정 메타데이터와 비밀값 저장소를 묶어 계정 관리 기능을 제공한다.
public final class AccountRepository: @unchecked Sendable {
  private let metadataStore: any AccountMetadataStoring
  private let credentialStore: any CredentialStoring
  private let lock = NSLock()

  public init(metadataStore: any AccountMetadataStoring, credentialStore: any CredentialStoring) {
    self.metadataStore = metadataStore
    self.credentialStore = credentialStore
  }

  public func loadAccounts() throws -> [ProviderAccount] {
    lock.lock()
    defer { lock.unlock() }
    return try metadataStore.loadAccounts()
  }

  public func saveAccounts(_ accounts: [ProviderAccount]) throws {
    lock.lock()
    defer { lock.unlock() }
    try metadataStore.saveAccounts(accounts)
  }

  public func credentials(for accountID: AccountID) throws -> AccountCredentials {
    try credentialStore.loadCredentials(for: accountID)
  }

  public func saveCredentials(_ credentials: AccountCredentials, for accountID: AccountID) throws {
    try credentialStore.saveCredentials(credentials, for: accountID)
  }

  public func deleteAccountData(for accountID: AccountID) throws {
    try credentialStore.deleteCredentials(for: accountID)
  }
}

extension AccountRepository: CredentialStoring {
  public func loadCredentials(for accountID: AccountID) throws -> AccountCredentials {
    try credentials(for: accountID)
  }

  public func deleteCredentials(for accountID: AccountID) throws {
    try deleteAccountData(for: accountID)
  }

  public func compareAndSaveCredentials(
    _ updated: AccountCredentials,
    ifCurrent previous: AccountCredentials,
    for accountID: AccountID
  ) throws -> Bool {
    try credentialStore.compareAndSaveCredentials(updated, ifCurrent: previous, for: accountID)
  }
}
