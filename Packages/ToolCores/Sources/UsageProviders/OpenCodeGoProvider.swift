import Foundation
import UsageCore

struct OpenCodeGoUsageResponse: Decodable {
  struct Meter: Decodable {
    let status: String?
    let percent: FlexibleDouble?
    let resetsAt: FlexibleString?
  }

  struct Usage: Decodable {
    let rolling: Meter?
    let weekly: Meter?
    let monthly: Meter?
  }

  let usage: Usage
}

public enum OpenCodeGoUsageParser {
  public static func parse(data: Data) throws -> [UsageMetric] {
    let response: OpenCodeGoUsageResponse
    do {
      response = try JSONDecoder().decode(OpenCodeGoUsageResponse.self, from: data)
    } catch {
      throw UsageProviderError.decoding(String(localized: "OpenCode Go 사용량 응답 형식이 다릅니다: \(error.localizedDescription)"))
    }
    let usage = response.usage
    var metrics: [UsageMetric] = []
    metrics.append(contentsOf: meter(usage.rolling, id: "rolling", title: String(localized: "롤링 (5시간)"), window: 5 * 3600, primary: true))
    metrics.append(contentsOf: meter(usage.weekly, id: "weekly", title: String(localized: "주간"), window: 7 * 86400, primary: false))
    metrics.append(contentsOf: meter(usage.monthly, id: "monthly", title: String(localized: "월간"), window: 30 * 86400, primary: false))

    guard !metrics.isEmpty else {
      throw UsageProviderError.decoding(String(localized: "OpenCode Go 응답에 사용량 창이 없습니다"))
    }
    if !metrics.contains(where: \.isPrimary) {
      metrics[0].isPrimary = true
    }
    return metrics
  }

  private static func meter(_ meter: OpenCodeGoUsageResponse.Meter?, id: String, title: String, window: TimeInterval, primary: Bool) -> [UsageMetric] {
    guard let meter else { return [] }
    let status = meter.status?.lowercased()
    let limited = status == "rate-limited"
    var fraction = meter.percent.map { $0.value / 100 }
    if fraction == nil, limited { fraction = 1 }
    let resetsAt = meter.resetsAt.flatMap { raw -> Date? in
      if let date = FlexibleISO8601.date(from: raw.value) {
        return date
      }
      if let epoch = Double(raw.value) {
        return FlexibleISO8601.date(fromEpoch: epoch)
      }
      return nil
    }
    var detail: String?
    if limited {
      detail = String(localized: "한도 도달")
    } else if let status, !status.isEmpty, status != "ok" {
      detail = String(localized: "상태 \(status)")
    }
    return [UsageMetric(
      id: id,
      title: title,
      usedFraction: fraction,
      resetsAt: resetsAt,
      window: window,
      detail: detail,
      isPrimary: primary
    )]
  }
}

public final class OpenCodeGoProvider: UsageProvider, AccountAutoImporting, @unchecked Sendable {
  public static let providerID: ProviderID = "opencode-go"
  private static let documentedUsageURL = URL(string: "https://opencode.ai/inference/go/v1/usage")!
  private static let alternateUsageURL = URL(string: "https://opencode.ai/zen/go/v1/usage")!

  public let descriptor: ProviderDescriptor
  private let environment: LocalEnvironment

  public init(environment: LocalEnvironment = .live) {
    self.environment = environment
    self.descriptor = ProviderDescriptor(
      id: Self.providerID,
      displayName: "OpenCode Go",
      summary: String(localized: "OpenCode Go 구독의 롤링 5시간·주간·월간 한도"),
      icon: .symbol("chevron.left.forwardslash.chevron.right"),
      tint: RGBAColor(hex: 0x5A67D8),
      credentialFields: [
        CredentialFieldSpec(
          id: "apiKey",
          title: String(localized: "OpenCode Go API 키"),
          kind: .secret,
          isRequired: true,
          placeholder: "oc_sk_...",
          help: String(localized: "OpenCode Console의 Account > Personal API keys에서 발급한 키입니다.")
        ),
        CredentialFieldSpec(
          id: "organizationId",
          title: String(localized: "조직 ID (선택)"),
          kind: .text,
          isRequired: false,
          placeholder: String(localized: "비우면 생략"),
          help: String(localized: "조직 ID가 필요한 키라면 x-opencode-org-id 헤더로 전송합니다.")
        ),
      ],
      documentationURL: URL(string: "https://opencode.ai/docs/go#usage")
    )
  }

  public func fetchUsage(
    for account: ProviderAccount,
    credentials: AccountCredentials,
    context: ProviderContext
  ) async throws -> UsageFetchResult {
    guard let apiKey = credentials["apiKey"], !apiKey.isEmpty else {
      throw UsageProviderError.configuration(String(localized: "OpenCode Go API 키가 비어 있습니다."))
    }
    var headers = ProviderHTTP.defaultHeaders(userAgent: "b-tool/1.0 (macOS)")
    headers["Authorization"] = "Bearer \(apiKey)"
    let organizationID = descriptor.resolvedOption("organizationId", in: account)
    if !organizationID.isEmpty {
      headers["x-opencode-org-id"] = organizationID
    }

    var response = try await context.http.send(HTTPRequest(url: Self.documentedUsageURL, headers: headers, timeout: context.timeout))
    if response.statusCode == 404 || response.statusCode == 405 {
      response = try await context.http.send(HTTPRequest(url: Self.alternateUsageURL, headers: headers, timeout: context.timeout))
    }

    if (200..<300).contains(response.statusCode) {
      let metrics = try OpenCodeGoUsageParser.parse(data: response.body)
      return UsageFetchResult(metrics: metrics, planName: nil)
    }
    switch response.statusCode {
    case 401:
      throw UsageProviderError.authentication(String(localized: "OpenCode API 키가 유효하지 않거나 만료되었습니다."))
    case 403:
      throw UsageProviderError.authentication(String(localized: "OpenCode Go 구독이 필요하거나 키 권한이 부족합니다(HTTP 403)."))
    case 429:
      throw UsageProviderError.rateLimited(
        message: ProviderHTTP.message(from: response),
        retryAfter: ProviderHTTP.retryAfter(from: response, now: context.currentDate())
      )
    default:
      throw UsageProviderError.server(status: response.statusCode, message: ProviderHTTP.message(from: response))
    }
  }

  public var autoImportSources: [AutoImportSource] {
    [
      AutoImportSource(
        id: "opencode-legacy-auth",
        title: String(localized: "OpenCode auth.json에서 가져오기"),
        detail: String(localized: "~/.local/share/opencode/auth.json의 opencode-go 항목")
      ),
    ]
  }

  public func importAccount(from sourceID: String, context: ProviderContext) async throws -> ImportedAccount {
    guard sourceID == "opencode-legacy-auth" else {
      throw UsageProviderError.configuration(String(localized: "지원하지 않는 가져오기 원본입니다: \(sourceID)"))
    }
    let candidates = [
      "~/.local/share/opencode/auth.json",
      "~/Library/Application Support/opencode/auth.json",
    ]
    for candidate in candidates {
      let path = environment.resolvePath(candidate)
      guard let data = try? environment.readFile(path),
            let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let entry = root["opencode-go"] as? [String: Any],
            let key = JSONValue.string(entry["key"]), !key.isEmpty else {
        continue
      }
      return ImportedAccount(
        suggestedLabel: "OpenCode Go",
        options: [:],
        credentials: AccountCredentials(["apiKey": key])
      )
    }
    throw UsageProviderError.configuration(
      String(localized: "OpenCode Go 키를 auth.json에서 찾지 못했습니다. OpenCode Console에서 personal API key를 직접 입력하세요.")
    )
  }
}
