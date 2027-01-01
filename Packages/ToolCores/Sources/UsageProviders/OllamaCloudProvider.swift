import Foundation
import UsageCore

public enum OllamaBalanceParser {
  public static func parse(data: Data) throws -> [UsageMetric] {
    guard let object = try? JSONSerialization.jsonObject(with: data), let root = object as? [String: Any] else {
      throw UsageProviderError.decoding(String(localized: "Ollama Cloud 응답이 JSON 객체가 아닙니다"))
    }
    guard let included = root["included"] as? [String: Any] else {
      throw UsageProviderError.decoding(String(localized: "Ollama Cloud 응답에 included 항목이 없습니다"))
    }

    var metrics: [UsageMetric] = []

    if included["session"] is [String: Any] || included["weekly"] is [String: Any] {
      metrics.append(contentsOf: parseLegacyWindows(included))
    } else if included["allowance_usd"] != nil || included["balance_usd"] != nil {
      metrics.append(contentsOf: parseCreditsPlan(included))
    } else {
      throw UsageProviderError.decoding(String(localized: "예상하지 못한 Ollama Cloud 사용량 응답 형식입니다"))
    }

    if let purchased = root["purchased"] as? [String: Any], let balance = JSONValue.double(purchased["balance_usd"]) {
      metrics.append(UsageMetric(
        id: "purchased-credits",
        title: String(localized: "구매 크레딧"),
        detail: String(localized: "잔액 \(usdText(balance))")
      ))
    }

    guard !metrics.isEmpty else {
      throw UsageProviderError.decoding(String(localized: "Ollama Cloud 응답에서 사용량 정보를 찾지 못했습니다"))
    }
    if !metrics.contains(where: \.isPrimary) {
      metrics[0].isPrimary = true
    }
    return metrics
  }

  private static func parseLegacyWindows(_ included: [String: Any]) -> [UsageMetric] {
    var metrics: [UsageMetric] = []
    if let session = included["session"] as? [String: Any] {
      metrics.append(legacyMetric(session, id: "session", title: String(localized: "세션"), primary: true))
    }
    if let weekly = included["weekly"] as? [String: Any] {
      metrics.append(legacyMetric(weekly, id: "weekly", title: String(localized: "주간"), primary: false))
    }
    return metrics
  }

  private static func legacyMetric(_ object: [String: Any], id: String, title: String, primary: Bool) -> UsageMetric {
    var fraction: Double?
    if let remaining = JSONValue.double(object["remaining_percent"]) {
      fraction = (100 - remaining) / 100
    } else if let used = JSONValue.double(object["used_percent"]) {
      fraction = used / 100
    }
    let resetsAt = JSONValue.string(object["resets_at"]).flatMap(FlexibleISO8601.date(from:))
    return UsageMetric(
      id: id,
      title: title,
      usedFraction: fraction,
      resetsAt: resetsAt,
      isPrimary: primary
    )
  }

  private static func parseCreditsPlan(_ included: [String: Any]) -> [UsageMetric] {
    let allowance = JSONValue.double(included["allowance_usd"])
    let balance = JSONValue.double(included["balance_usd"])
    let period = included["period"] as? [String: Any]
    let from = JSONValue.string(period?["from"]).flatMap(FlexibleISO8601.date(from:))
    let until = JSONValue.string(period?["until"]).flatMap(FlexibleISO8601.date(from:))
    let window = (from != nil && until != nil) ? until!.timeIntervalSince(from!) : nil

    guard let balance else {
      if let allowance {
        return [UsageMetric(
          id: "monthly-credits",
          title: String(localized: "월간 포함 크레딧"),
          usedFraction: nil,
          used: nil,
          limit: allowance,
          unit: "USD",
          resetsAt: until,
          window: window,
          detail: String(localized: "잔액 정보 없음 (한도 \(usdText(allowance)))"),
          isPrimary: true
        )]
      }
      return []
    }

    if let allowance, allowance > 0 {
      let used = max(0, allowance - balance)
      return [UsageMetric(
        id: "monthly-credits",
        title: String(localized: "월간 포함 크레딧"),
        usedFraction: used / allowance,
        used: used,
        limit: allowance,
        unit: "USD",
        resetsAt: until,
        window: window,
        detail: String(localized: "잔액 \(usdText(balance)) / \(usdText(allowance))"),
        isPrimary: true
      )]
    }

    if let allowance, allowance == 0 {
      return [UsageMetric(
        id: "monthly-credits",
        title: String(localized: "월간 포함 크레딧"),
        usedFraction: nil,
        used: nil,
        limit: 0,
        unit: "USD",
        resetsAt: until,
        window: window,
        detail: String(localized: "잔액 \(usdText(balance))"),
        isPrimary: true
      )]
    }

    return [UsageMetric(
      id: "monthly-credits",
      title: String(localized: "포함 크레딧 잔액"),
      detail: String(localized: "잔액 \(usdText(balance))"),
      isPrimary: true
    )]
  }
}

public final class OllamaCloudProvider: UsageProvider, @unchecked Sendable {
  public static let providerID: ProviderID = "ollama-cloud"
  private static let balanceURL = URL(string: "https://ollama.com/api/balance")!

  public let descriptor: ProviderDescriptor

  public init() {
    self.descriptor = ProviderDescriptor(
      id: Self.providerID,
      displayName: "Ollama Cloud",
      summary: String(localized: "Ollama Cloud의 월간 크레딧 또는 세션·주간 한도"),
      icon: .symbol("cloud.fill"),
      tint: RGBAColor(hex: 0x525C6B),
      credentialFields: [
        CredentialFieldSpec(
          id: "apiKey",
          title: String(localized: "Ollama Cloud API 키"),
          kind: .secret,
          isRequired: true,
          placeholder: String(localized: "ollama.com/settings/keys에서 발급한 키"),
          help: String(localized: "Ollama Cloud는 사용자당 분당 10회 요청 한도가 있어 계정당 1분에 1회만 조회합니다.")
        ),
      ],
      documentationURL: URL(string: "https://docs.ollama.com/api/balance.md")
    )
  }

  public func fetchUsage(
    for account: ProviderAccount,
    credentials: AccountCredentials,
    context: ProviderContext
  ) async throws -> UsageFetchResult {
    guard let apiKey = credentials["apiKey"], !apiKey.isEmpty else {
      throw UsageProviderError.configuration(String(localized: "Ollama Cloud API 키가 비어 있습니다."))
    }
    var headers = ProviderHTTP.defaultHeaders(userAgent: "b-tool/1.0 (macOS)")
    headers["Authorization"] = "Bearer \(apiKey)"
    let request = HTTPRequest(url: Self.balanceURL, headers: headers, timeout: context.timeout)
    let response = try await context.http.send(request)

    if (200..<300).contains(response.statusCode) {
      let metrics = try OllamaBalanceParser.parse(data: response.body)
      return UsageFetchResult(metrics: metrics, planName: nil)
    }
    switch response.statusCode {
    case 401:
      throw UsageProviderError.authentication(String(localized: "Ollama Cloud API 키가 유효하지 않습니다. ollama.com/settings/keys에서 키를 확인하세요."))
    case 403:
      throw UsageProviderError.authentication(String(localized: "Ollama Cloud 계정이 정지되었거나 접근이 거부되었습니다(HTTP 403)."))
    case 429:
      throw UsageProviderError.rateLimited(
        message: ProviderHTTP.message(from: response),
        retryAfter: ProviderHTTP.retryAfter(from: response, now: context.currentDate())
      )
    default:
      throw UsageProviderError.server(status: response.statusCode, message: ProviderHTTP.message(from: response))
    }
  }
}
