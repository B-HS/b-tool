import Foundation
import UsageCore
import UsageProviders

final class InMemoryMetadataStore: AccountMetadataStoring, @unchecked Sendable {
  private let lock = NSLock()
  private var accounts: [ProviderAccount]

  init(accounts: [ProviderAccount]) {
    self.accounts = accounts
  }

  func loadAccounts() throws -> [ProviderAccount] {
    lock.lock()
    defer { lock.unlock() }
    return accounts
  }

  func saveAccounts(_ accounts: [ProviderAccount]) throws {
    lock.lock()
    self.accounts = accounts
    lock.unlock()
  }
}

struct DemoHTTPClient: HTTPClient {
  func send(_ request: HTTPRequest) async throws -> HTTPResponse {
    throw UsageProviderError.network("데모 모드에서는 네트워크를 사용하지 않습니다")
  }
}

struct DemoUsageProvider: UsageProvider {
  let descriptor: ProviderDescriptor

  func fetchUsage(
    for account: ProviderAccount,
    credentials: AccountCredentials,
    context: ProviderContext
  ) async throws -> UsageFetchResult {
    let now = context.currentDate()
    let wobble = Double(Int(now.timeIntervalSince1970 / 60) % 7) * 0.01
    switch descriptor.id.rawValue {
    case "claude":
      return UsageFetchResult(
        metrics: [
          UsageMetric(
            id: "context",
            title: "컨텍스트",
            usedFraction: 0.42 + wobble,
            used: 84_500,
            limit: 200_000,
            unit: "tokens",
            detail: "84,500 / 200,000 토큰",
            isPrimary: true
          ),
          UsageMetric(
            id: "rate-five-hour",
            title: "세션 (5시간)",
            usedFraction: 0.23,
            resetsAt: now.addingTimeInterval(2 * 3600 + 15 * 60),
            window: 5 * 3600
          ),
          UsageMetric(
            id: "rate-seven-day",
            title: "주간",
            usedFraction: 0.41,
            resetsAt: now.addingTimeInterval(3 * 86400),
            window: 7 * 86400
          ),
          UsageMetric(id: "model", title: "모델", detail: "Opus"),
          UsageMetric(id: "session-cost", title: "세션 비용(추정)", detail: "$0.0123"),
          UsageMetric(id: "session-tokens", title: "세션 토큰", detail: "입력 15,500 · 출력 1,200"),
        ],
        planName: "Opus"
      )
    case "ollama-cloud":
      return UsageFetchResult(
        metrics: [
          UsageMetric(
            id: "monthly-credits",
            title: "월간 포함 크레딧",
            usedFraction: 0.275 + wobble,
            used: 27.5,
            limit: 100,
            unit: "USD",
            resetsAt: now.addingTimeInterval(18 * 86400),
            detail: "잔액 $72.50 / $100.00",
            isPrimary: true
          ),
          UsageMetric(id: "purchased-credits", title: "구매 크레딧", detail: "잔액 $25.00"),
        ]
      )
    case "codex":
      return UsageFetchResult(
        metrics: [
          UsageMetric(
            id: "window-18000",
            title: "세션 (5시간)",
            usedFraction: 0.15 + wobble,
            resetsAt: now.addingTimeInterval(3 * 3600),
            window: 18000,
            isPrimary: true
          ),
          UsageMetric(
            id: "window-604800",
            title: "주간",
            usedFraction: 0.05,
            resetsAt: now.addingTimeInterval(5 * 86400),
            window: 604800
          ),
          UsageMetric(id: "credits", title: "크레딧 잔액", detail: "$9.99 남음"),
        ],
        planName: "Pro"
      )
    case "opencode-go":
      return UsageFetchResult(
        metrics: [
          UsageMetric(
            id: "rolling",
            title: "롤링 (5시간)",
            usedFraction: 0.30 + wobble,
            resetsAt: now.addingTimeInterval(2 * 3600),
            window: 5 * 3600,
            isPrimary: true
          ),
          UsageMetric(
            id: "weekly",
            title: "주간",
            usedFraction: 0.20,
            resetsAt: now.addingTimeInterval(4 * 86400),
            window: 7 * 86400
          ),
          UsageMetric(
            id: "monthly",
            title: "월간",
            usedFraction: 0.10,
            resetsAt: now.addingTimeInterval(20 * 86400),
            window: 30 * 86400
          ),
        ],
        planName: "Go"
      )
    default:
      return UsageFetchResult(metrics: [UsageMetric(id: "demo", title: "데모", usedFraction: 0.5, isPrimary: true)])
    }
  }
}

enum DemoMode {
  static func makeCatalog() -> ProviderCatalog {
    let base = BuiltInProviders.makeCatalog()
    return ProviderCatalog(providers: base.allProviders.map { DemoUsageProvider(descriptor: $0.descriptor) })
  }

  static func makeRepository() -> AccountRepository {
    let now = Date()
    let accounts = [
      ProviderAccount(providerID: "claude", label: "Claude Code (로컬)", createdAt: now),
      ProviderAccount(providerID: "claude", label: "Claude Code (작업)", createdAt: now.addingTimeInterval(1)),
      ProviderAccount(providerID: "ollama-cloud", label: "Ollama Cloud", createdAt: now.addingTimeInterval(2)),
      ProviderAccount(providerID: "codex", label: "Codex Pro", options: ["authFilePath": "~/.codex/auth.json"], createdAt: now.addingTimeInterval(3)),
      ProviderAccount(providerID: "opencode-go", label: "OpenCode Go", createdAt: now.addingTimeInterval(4)),
    ]
    var credentials: [AccountID: AccountCredentials] = [:]
    for account in accounts {
      switch account.providerID.rawValue {
      case "ollama-cloud":
        credentials[account.id] = AccountCredentials(["apiKey": "demo-ollama-key"])
      case "opencode-go":
        credentials[account.id] = AccountCredentials(["apiKey": "demo-opencode-key"])
      default:
        break
      }
    }
    return AccountRepository(
      metadataStore: InMemoryMetadataStore(accounts: accounts),
      credentialStore: InMemoryCredentialStore(credentials)
    )
  }

  static func makeHTTPClient() -> HTTPClient {
    DemoHTTPClient()
  }
}
