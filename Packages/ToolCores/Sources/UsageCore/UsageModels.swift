import Foundation

public struct UsageMetric: Identifiable, Hashable, Codable, Sendable {
  public let id: String
  public var title: String
  public var usedFraction: Double?
  public var used: Double?
  public var limit: Double?
  public var unit: String?
  public var resetsAt: Date?
  public var window: TimeInterval?
  public var detail: String?
  public var isPrimary: Bool

  public init(
    id: String,
    title: String,
    usedFraction: Double? = nil,
    used: Double? = nil,
    limit: Double? = nil,
    unit: String? = nil,
    resetsAt: Date? = nil,
    window: TimeInterval? = nil,
    detail: String? = nil,
    isPrimary: Bool = false
  ) {
    self.id = id
    self.title = title
    self.used = used
    self.limit = limit
    self.unit = unit
    self.resetsAt = resetsAt
    self.window = window
    self.detail = detail
    self.isPrimary = isPrimary
    if let usedFraction {
      self.usedFraction = usedFraction
    } else if let used, let limit, limit > 0 {
      self.usedFraction = used / limit
    } else {
      self.usedFraction = nil
    }
  }

  /// 0...1 범위로 자른 값. 게이지 채움에 쓴다.
  public var clampedFraction: Double {
    guard let usedFraction else { return 0 }
    return min(max(usedFraction, 0), 1)
  }
}

public struct UsageSnapshot: Equatable, Codable, Sendable {
  public var accountID: AccountID
  public var providerID: ProviderID
  public var fetchedAt: Date
  public var planName: String?
  public var metrics: [UsageMetric]

  public init(
    accountID: AccountID,
    providerID: ProviderID,
    fetchedAt: Date,
    planName: String? = nil,
    metrics: [UsageMetric]
  ) {
    self.accountID = accountID
    self.providerID = providerID
    self.fetchedAt = fetchedAt
    self.planName = planName
    self.metrics = metrics
  }

  public var primaryMetric: UsageMetric? {
    metrics.first(where: \.isPrimary) ?? metrics.first
  }

  public var secondaryMetrics: [UsageMetric] {
    guard let primary = primaryMetric else { return [] }
    return metrics.filter { $0.id != primary.id }
  }
}

public enum UsageFailureKind: String, Codable, Sendable {
  case authentication
  case configuration
  case network
  case rateLimited
  case server
  case decoding
  case unsupported
  case unknown
}

public struct UsageFailure: Equatable, Codable, Sendable {
  public var kind: UsageFailureKind
  public var message: String
  public var occurredAt: Date

  public init(kind: UsageFailureKind, message: String, occurredAt: Date) {
    self.kind = kind
    self.message = message
    self.occurredAt = occurredAt
  }

  public init(error: Error, at date: Date) {
    if let providerError = error as? UsageProviderError {
      self.init(kind: providerError.failureKind, message: providerError.message, occurredAt: date)
      return
    }
    if let urlError = error as? URLError {
      self.init(kind: .network, message: Self.message(for: urlError), occurredAt: date)
      return
    }
    self.init(kind: .unknown, message: error.localizedDescription, occurredAt: date)
  }

  private static func message(for error: URLError) -> String {
    switch error.code {
    case .notConnectedToInternet:
      return String(localized: "인터넷에 연결되어 있지 않습니다")
    case .timedOut:
      return String(localized: "요청 시간이 초과되었습니다")
    case .cannotFindHost, .cannotConnectToHost, .dnsLookupFailed:
      return String(localized: "서버에 연결하지 못했습니다")
    case .networkConnectionLost:
      return String(localized: "네트워크 연결이 끊어졌습니다")
    default:
      return String(localized: "네트워크 오류: \(error.localizedDescription)")
    }
  }
}

public struct AccountUsage: Equatable, Sendable {
  public var accountID: AccountID
  public var providerID: ProviderID
  public var snapshot: UsageSnapshot?
  public var failure: UsageFailure?
  public var isLoading: Bool
  public var lastAttemptAt: Date?
  public var lastSuccessAt: Date?

  public init(
    accountID: AccountID,
    providerID: ProviderID,
    snapshot: UsageSnapshot? = nil,
    failure: UsageFailure? = nil,
    isLoading: Bool = false,
    lastAttemptAt: Date? = nil,
    lastSuccessAt: Date? = nil
  ) {
    self.accountID = accountID
    self.providerID = providerID
    self.snapshot = snapshot
    self.failure = failure
    self.isLoading = isLoading
    self.lastAttemptAt = lastAttemptAt
    self.lastSuccessAt = lastSuccessAt
  }

  public var hasStaleSnapshot: Bool {
    snapshot != nil && failure != nil
  }
}
