import Foundation

public struct ProviderContext: Sendable {
  public let http: any HTTPClient
  public let now: @Sendable () -> Date
  public let timeout: TimeInterval

  public init(
    http: any HTTPClient,
    now: @escaping @Sendable () -> Date = { Date() },
    timeout: TimeInterval = 20
  ) {
    self.http = http
    self.now = now
    self.timeout = timeout
  }

  public func currentDate() -> Date {
    now()
  }
}

public struct UsageFetchResult: Equatable, Sendable {
  public var metrics: [UsageMetric]
  public var planName: String?
  public var updatedCredentials: AccountCredentials?
  public var note: String?

  public init(
    metrics: [UsageMetric],
    planName: String? = nil,
    updatedCredentials: AccountCredentials? = nil,
    note: String? = nil
  ) {
    self.metrics = metrics
    self.planName = planName
    self.updatedCredentials = updatedCredentials
    self.note = note
  }
}

/// Usage를 조회하는 Provider 계약. 새 Provider는 이 프로토콜을 구현하고 카탈로그에 등록한다.
public protocol UsageProvider: Sendable {
  var descriptor: ProviderDescriptor { get }
  func fetchUsage(
    for account: ProviderAccount,
    credentials: AccountCredentials,
    context: ProviderContext
  ) async throws -> UsageFetchResult
}

public struct AutoImportSource: Identifiable, Hashable, Sendable {
  public let id: String
  public let title: String
  public let detail: String?

  public init(id: String, title: String, detail: String? = nil) {
    self.id = id
    self.title = title
    self.detail = detail
  }
}

public struct ImportedAccount: Equatable, Sendable {
  public var suggestedLabel: String
  public var options: [String: String]
  public var credentials: AccountCredentials

  public init(
    suggestedLabel: String,
    options: [String: String] = [:],
    credentials: AccountCredentials = AccountCredentials()
  ) {
    self.suggestedLabel = suggestedLabel
    self.options = options
    self.credentials = credentials
  }
}

/// 로컬 CLI 저장소(Keychain, 설정 파일)에서 계정을 가져오는 선택 기능.
/// 사용자가 계정 관리 화면에서 명시적으로 요청할 때만 호출한다.
public protocol AccountAutoImporting: Sendable {
  var autoImportSources: [AutoImportSource] { get }
  func importAccount(from sourceID: String, context: ProviderContext) async throws -> ImportedAccount
  /// 계정 여러 개를 한 번에 가져오는 선택 기능. 프로필이 여러 개인 Provider가 구현한다.
  func importAccounts(
    from sourceID: String,
    context: ProviderContext,
    existingAccounts: [ProviderAccount]
  ) async throws -> [ImportedAccount]
}

public extension AccountAutoImporting {
  func importAccounts(
    from sourceID: String,
    context: ProviderContext,
    existingAccounts: [ProviderAccount]
  ) async throws -> [ImportedAccount] {
    [try await importAccount(from: sourceID, context: context)]
  }
}
