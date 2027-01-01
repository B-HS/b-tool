import Foundation

public enum RefreshReason: String, Sendable {
  case initial
  case timer
  case manual
  case wake
  case accountsChanged
}

public struct UsagePreviewResult: Equatable, Sendable {
  public var usage: AccountUsage
  public var updatedCredentials: AccountCredentials?

  public init(usage: AccountUsage, updatedCredentials: AccountCredentials? = nil) {
    self.usage = usage
    self.updatedCredentials = updatedCredentials
  }
}

/// Provider가 회전된 자격 증명을 얻었지만 이어지는 처리에서 실패했을 때 원래 오류와 함께 회전 값을 전달한다.
public struct UsageCredentialRotationError: Error, @unchecked Sendable {
  public let underlying: any Error
  public let updatedCredentials: AccountCredentials

  public init(underlying: any Error, updatedCredentials: AccountCredentials) {
    self.underlying = underlying
    self.updatedCredentials = updatedCredentials
  }
}

/// 계정별 Usage 조회를 조율한다. 같은 계정의 동시 요청은 진행 중인 작업 하나로 합친다.
public actor UsageService {
  private struct PendingCredentialUpdate: Sendable {
    let previous: AccountCredentials
    let updated: AccountCredentials
  }

  private struct FetchOutcome: Sendable {
    var usage: AccountUsage
    var pendingCredentialUpdate: PendingCredentialUpdate?
  }

  private struct InFlight {
    let id: UUID
    let task: Task<FetchOutcome, Never>
  }

  private let catalog: ProviderCatalog
  private let credentialStore: any CredentialStoring
  private let http: any HTTPClient
  private let now: @Sendable () -> Date
  private let timeout: TimeInterval

  private var accounts: [ProviderAccount] = []
  private var usages: [AccountID: AccountUsage] = [:]
  private var inFlight: [AccountID: InFlight] = [:]

  public init(
    catalog: ProviderCatalog,
    credentialStore: any CredentialStoring,
    http: any HTTPClient,
    now: @escaping @Sendable () -> Date = { Date() },
    timeout: TimeInterval = 20
  ) {
    self.catalog = catalog
    self.credentialStore = credentialStore
    self.http = http
    self.now = now
    self.timeout = timeout
  }

  public func setAccounts(_ accounts: [ProviderAccount]) {
    self.accounts = accounts
    let valid = Set(accounts.map(\.id))
    usages = usages.filter { valid.contains($0.key) }
  }

  public func cachedUsages() -> [AccountUsage] {
    Array(usages.values)
  }

  public func cachedUsage(for accountID: AccountID) -> AccountUsage? {
    usages[accountID]
  }

  public func refreshAll() async -> [AccountUsage] {
    let targets = accounts.filter(\.isEnabled)
    guard !targets.isEmpty else { return [] }
    var results: [AccountUsage] = []
    await withTaskGroup(of: AccountUsage.self) { group in
      for account in targets {
        group.addTask { await self.refresh(account) }
      }
      for await usage in group {
        results.append(usage)
      }
    }
    return results
  }

  public func refresh(_ account: ProviderAccount) async -> AccountUsage {
    let item: InFlight
    if let existing = inFlight[account.id] {
      item = existing
    } else {
      let created = InFlight(id: UUID(), task: makeTask(for: account))
      inFlight[account.id] = created
      item = created
    }

    let outcome = await item.task.value
    if inFlight[account.id]?.id == item.id {
      inFlight[account.id] = nil
    }

    var merged = outcome.usage
    merged.accountID = account.id
    merged.providerID = account.providerID

    // 회전된 자격 증명은 조회 중 계정이 삭제되거나 사용자가 자격 증명을 바꾼 경우 덮어쓰지 않는다.
    if let pending = outcome.pendingCredentialUpdate,
       accounts.contains(where: { $0.id == account.id }) {
      do {
        _ = try credentialStore.compareAndSaveCredentials(
          pending.updated,
          ifCurrent: pending.previous,
          for: account.id
        )
      } catch {
        merged.failure = UsageFailure(error: error, at: now())
      }
    }

    if merged.snapshot != nil {
      merged.lastSuccessAt = merged.lastSuccessAt ?? usages[account.id]?.lastSuccessAt
    } else if let previous = usages[account.id] {
      merged.snapshot = previous.snapshot
      merged.lastSuccessAt = previous.lastSuccessAt
    }
    if accounts.contains(where: { $0.id == account.id }) {
      usages[account.id] = merged
    }
    return merged
  }

  /// 저장하지 않고 계정 관리 화면의 연결 테스트용으로만 조회한다. 회전된 자격 증명은 함께 돌려준다.
  public func previewFetch(account: ProviderAccount, credentials: AccountCredentials) async -> UsagePreviewResult {
    let context = ProviderContext(http: http, now: now, timeout: timeout)
    let outcome = await Self.performFetch(
      account: account,
      credentials: credentials,
      catalog: catalog,
      credentialStore: nil,
      context: context
    )
    return UsagePreviewResult(usage: outcome.usage, updatedCredentials: outcome.pendingCredentialUpdate?.updated)
  }

  private func makeTask(for account: ProviderAccount) -> Task<FetchOutcome, Never> {
    let catalog = catalog
    let credentialStore = credentialStore
    let context = ProviderContext(http: http, now: now, timeout: timeout)
    return Task<FetchOutcome, Never> {
      await Self.performFetch(
        account: account,
        credentials: nil,
        catalog: catalog,
        credentialStore: credentialStore,
        context: context
      )
    }
  }

  private nonisolated static func performFetch(
    account: ProviderAccount,
    credentials: AccountCredentials?,
    catalog: ProviderCatalog,
    credentialStore: (any CredentialStoring)?,
    context: ProviderContext
  ) async -> FetchOutcome {
    let startedAt = context.currentDate()
    var usage = AccountUsage(
      accountID: account.id,
      providerID: account.providerID,
      isLoading: false,
      lastAttemptAt: startedAt
    )
    var resolvedCredentials = AccountCredentials()

    guard let provider = catalog.provider(for: account.providerID) else {
      usage.failure = UsageFailure(
        kind: .configuration,
        message: String(localized: "등록되지 않은 Provider입니다: \(account.providerID.rawValue)"),
        occurredAt: context.currentDate()
      )
      return FetchOutcome(usage: usage, pendingCredentialUpdate: nil)
    }

    do {
      if let credentials {
        resolvedCredentials = credentials
      } else if let credentialStore, !provider.descriptor.secretFieldIDs.isEmpty {
        resolvedCredentials = try credentialStore.loadCredentials(for: account.id)
      }

      try CredentialValidation.validate(
        account: account,
        credentials: resolvedCredentials,
        descriptor: provider.descriptor
      )

      let result = try await provider.fetchUsage(
        for: account,
        credentials: resolvedCredentials,
        context: context
      )

      var pending: PendingCredentialUpdate?
      if let updated = result.updatedCredentials, updated != resolvedCredentials {
        pending = PendingCredentialUpdate(previous: resolvedCredentials, updated: updated)
      }

      let fetchedAt = context.currentDate()
      usage.snapshot = UsageSnapshot(
        accountID: account.id,
        providerID: account.providerID,
        fetchedAt: fetchedAt,
        planName: result.planName,
        metrics: result.metrics
      )
      usage.lastSuccessAt = fetchedAt
      usage.failure = nil
      return FetchOutcome(usage: usage, pendingCredentialUpdate: pending)
    } catch let rotation as UsageCredentialRotationError {
      usage.failure = UsageFailure(error: rotation.underlying, at: context.currentDate())
      let pending = PendingCredentialUpdate(previous: resolvedCredentials, updated: rotation.updatedCredentials)
      return FetchOutcome(usage: usage, pendingCredentialUpdate: pending)
    } catch {
      usage.failure = UsageFailure(error: error, at: context.currentDate())
      return FetchOutcome(usage: usage, pendingCredentialUpdate: nil)
    }
  }
}
