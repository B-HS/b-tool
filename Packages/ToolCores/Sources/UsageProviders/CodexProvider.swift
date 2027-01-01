import Foundation
import UsageCore

struct CodexAuthCredentials: Equatable, Sendable {
  let accessToken: String
  let accountID: String?
  let accountEmail: String?
}

enum CodexAuthParser {
  static func parse(data: Data) throws -> CodexAuthCredentials {
    guard let object = try? JSONSerialization.jsonObject(with: data), let root = object as? [String: Any] else {
      throw UsageProviderError.configuration(String(localized: "Codex auth.json을 해석하지 못했습니다"))
    }
    let authMode = JSONValue.string(root["auth_mode"])?.lowercased()
    if let tokens = root["tokens"] as? [String: Any],
       let accessToken = JSONValue.string(tokens["access_token"]), !accessToken.isEmpty {
      let accountID = JSONValue.string(tokens["account_id"]).flatMap { $0.isEmpty ? nil : $0 }
      let email = idTokenEmail(JSONValue.string(tokens["id_token"]))
      return CodexAuthCredentials(accessToken: accessToken, accountID: accountID, accountEmail: email)
    }
    if authMode == "apikey" || (root["OPENAI_API_KEY"] as? String)?.isEmpty == false {
      throw UsageProviderError.unsupported(
        String(localized: "Codex API 키 로그인은 사용량 API를 지원하지 않습니다. ChatGPT 로그인(`codex login`)을 사용하세요.")
      )
    }
    throw UsageProviderError.configuration(
      String(localized: "Codex auth.json에 OAuth 토큰이 없습니다. 터미널에서 `codex login`을 실행하세요.")
    )
  }

  private static func idTokenEmail(_ idToken: String?) -> String? {
    guard let idToken else { return nil }
    let parts = idToken.split(separator: ".")
    guard parts.count >= 2 else { return nil }
    var payload = String(parts[1])
      .replacingOccurrences(of: "-", with: "+")
      .replacingOccurrences(of: "_", with: "/")
    let remainder = payload.count % 4
    if remainder > 0 {
      payload += String(repeating: "=", count: 4 - remainder)
    }
    guard let data = Data(base64Encoded: payload),
          let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
      return nil
    }
    return JSONValue.string(object["email"])
  }
}

struct CodexUsageResponse: Decodable {
  struct RateLimit: Decodable {
    let primaryWindow: LimitWindow?
    let secondaryWindow: LimitWindow?
  }

  struct LimitWindow: Decodable {
    let usedPercent: FlexibleDouble?
    let resetAt: FlexibleDouble?
    let limitWindowSeconds: FlexibleDouble?
  }

  struct Credits: Decodable {
    let hasCredits: Bool?
    let unlimited: Bool?
    let balance: FlexibleString?
  }

  struct AdditionalRateLimit: Decodable {
    let limitName: String?
    let meteredFeature: String?
    let rateLimit: RateLimit?
  }

  let planType: String?
  let rateLimit: RateLimit?
  let credits: Credits?
  let additionalRateLimits: [AdditionalRateLimit]?
}

public enum CodexUsageParser {
  public static func parse(data: Data) throws -> (metrics: [UsageMetric], planName: String?) {
    let response: CodexUsageResponse
    do {
      let decoder = JSONDecoder()
      decoder.keyDecodingStrategy = .convertFromSnakeCase
      response = try decoder.decode(CodexUsageResponse.self, from: data)
    } catch {
      throw UsageProviderError.decoding(String(localized: "Codex 사용량 응답 형식이 다릅니다: \(error.localizedDescription)"))
    }
    return (metrics(from: response), response.planType)
  }

  static func metrics(from response: CodexUsageResponse) -> [UsageMetric] {
    var metrics: [UsageMetric] = []
    var usedIDs = Set<String>()

    if let rateLimit = response.rateLimit {
      appendWindow(rateLimit.primaryWindow, prefix: nil, to: &metrics, usedIDs: &usedIDs)
      appendWindow(rateLimit.secondaryWindow, prefix: nil, to: &metrics, usedIDs: &usedIDs)
    }

    if let additional = response.additionalRateLimits {
      for (index, extra) in additional.enumerated() {
        let name = extra.limitName ?? extra.meteredFeature ?? String(localized: "추가 한도 \(index + 1)")
        if let rateLimit = extra.rateLimit {
          appendWindow(rateLimit.primaryWindow, prefix: name, to: &metrics, usedIDs: &usedIDs)
          appendWindow(rateLimit.secondaryWindow, prefix: name, to: &metrics, usedIDs: &usedIDs)
        }
      }
    }

    if !metrics.isEmpty {
      if let index = metrics.firstIndex(where: { $0.window == 18000 }) {
        metrics[index].isPrimary = true
      } else {
        metrics[0].isPrimary = true
      }
    }

    if let credits = response.credits, credits.hasCredits == true {
      if credits.unlimited == true {
        metrics.append(UsageMetric(id: "credits", title: String(localized: "크레딧"), detail: String(localized: "무제한")))
      } else if let balance = credits.balance?.value, !balance.isEmpty {
        metrics.append(UsageMetric(id: "credits", title: String(localized: "크레딧 잔액"), detail: String(localized: "$\(balance) 남음")))
      }
    }

    return metrics
  }

  private static func appendWindow(
    _ window: CodexUsageResponse.LimitWindow?,
    prefix: String?,
    to metrics: inout [UsageMetric],
    usedIDs: inout Set<String>
  ) {
    guard let window else { return }
    let seconds = window.limitWindowSeconds?.value
    let clampedSeconds = Self.clampedSeconds(seconds)
    let usedPercent = window.usedPercent?.value
    let resetsAt = window.resetAt.map { FlexibleISO8601.date(fromEpoch: $0.value) }
    if usedPercent == nil && resetsAt == nil { return }

    let baseTitle = windowTitle(seconds: seconds)
    let title = prefix.map { "\($0) · \(baseTitle)" } ?? baseTitle
    let idBase: String
    if let prefix {
      idBase = "limit-\(slug(prefix))-\(clampedSeconds ?? 0)"
    } else {
      idBase = "window-\(clampedSeconds ?? 0)"
    }
    var id = idBase
    var suffix = 2
    while !usedIDs.insert(id).inserted {
      id = "\(idBase)-\(suffix)"
      suffix += 1
    }
    metrics.append(UsageMetric(
      id: id,
      title: title,
      usedFraction: usedPercent.map { $0 / 100 },
      resetsAt: resetsAt,
      window: seconds
    ))
  }

  private static func clampedSeconds(_ seconds: Double?) -> Int? {
    guard let seconds, seconds.isFinite, seconds >= 0 else { return nil }
    return Int(min(seconds.rounded(), 9_999_999_999))
  }

  private static func windowTitle(seconds: Double?) -> String {
    guard let total = clampedSeconds(seconds) else { return String(localized: "한도") }
    switch total {
    case 18000: return String(localized: "세션 (5시간)")
    case 604800: return String(localized: "주간")
    case 2592000: return String(localized: "월간")
    case 3600: return String(localized: "1시간")
    case 86400: return String(localized: "일간")
    default:
      let hours = total / 3600
      if hours >= 24, hours % 24 == 0 {
        return String(localized: "\(hours / 24)일")
      }
      return String(localized: "\(hours)시간")
    }
  }

  private static func slug(_ text: String) -> String {
    let lowered = text.lowercased()
    var result = ""
    var lastWasDash = false
    for scalar in lowered.unicodeScalars {
      if CharacterSet.alphanumerics.contains(scalar) {
        result.unicodeScalars.append(scalar)
        lastWasDash = false
      } else if !lastWasDash, !result.isEmpty {
        result.append("-")
        lastWasDash = true
      }
    }
    while result.hasSuffix("-") { result.removeLast() }
    return result.isEmpty ? "limit" : result
  }
}

public final class CodexProvider: UsageProvider, AccountAutoImporting, @unchecked Sendable {
  public static let providerID: ProviderID = "codex"
  private static let usageURL = URL(string: "https://chatgpt.com/backend-api/wham/usage")!
  private static let defaultAuthPath = "~/.codex/auth.json"

  public let descriptor: ProviderDescriptor
  private let environment: LocalEnvironment

  public init(environment: LocalEnvironment = .live) {
    self.environment = environment
    self.descriptor = ProviderDescriptor(
      id: Self.providerID,
      displayName: "ChatGPT (Codex)",
      summary: String(localized: "ChatGPT/Codex 로그인의 5시간·주간 한도와 크레딧"),
      icon: .symbol("terminal.fill"),
      tint: RGBAColor(hex: 0x10A37F),
      credentialFields: [
        CredentialFieldSpec(
          id: "authFilePath",
          title: String(localized: "Codex auth.json 경로"),
          kind: .filePath,
          isRequired: true,
          placeholder: "~/.codex/auth.json",
          help: String(localized: "CODEX_HOME을 계정마다 분리하면 여러 계정을 등록할 수 있습니다. 앱은 파일을 읽기만 하고 토큰을 갱신하지 않습니다."),
          defaultValue: Self.defaultAuthPath
        ),
      ],
      documentationURL: URL(string: "https://learn.chatgpt.com/docs")
    )
  }

  public func fetchUsage(
    for account: ProviderAccount,
    credentials: AccountCredentials,
    context: ProviderContext
  ) async throws -> UsageFetchResult {
    let pathOption = descriptor.resolvedOption("authFilePath", in: account)
    let path = environment.resolvePath(pathOption)
    let data: Data
    do {
      data = try environment.readFile(path)
    } catch {
      throw UsageProviderError.configuration(
        String(localized: "Codex 자격 증명 파일을 찾지 못했습니다: \(pathOption). 터미널에서 `codex login`을 실행하세요.")
      )
    }
    let auth = try CodexAuthParser.parse(data: data)

    var headers = ProviderHTTP.defaultHeaders(userAgent: "codex-cli")
    headers["Authorization"] = "Bearer \(auth.accessToken)"
    if let accountID = auth.accountID, !accountID.isEmpty {
      headers["ChatGPT-Account-Id"] = accountID
    }
    let request = HTTPRequest(url: Self.usageURL, headers: headers, timeout: context.timeout)
    let response = try await context.http.send(request)
    if (200..<300).contains(response.statusCode) {
      let parsed = try CodexUsageParser.parse(data: response.body)
      return UsageFetchResult(metrics: parsed.metrics, planName: planDisplayName(parsed.planName))
    }
    switch response.statusCode {
    case 401:
      throw UsageProviderError.authentication(
        String(localized: "ChatGPT/Codex 토큰이 만료되었거나 무효합니다. 터미널에서 `codex login`으로 다시 로그인하세요.")
      )
    case 403:
      throw UsageProviderError.authentication(
        String(localized: "ChatGPT 사용량 API 접근이 거부되었습니다(HTTP 403). 플랜이나 워크스페이스 설정을 확인하세요.")
      )
    case 429:
      throw UsageProviderError.rateLimited(
        message: ProviderHTTP.message(from: response),
        retryAfter: ProviderHTTP.retryAfter(from: response, now: context.currentDate())
      )
    default:
      throw UsageProviderError.server(status: response.statusCode, message: ProviderHTTP.message(from: response))
    }
  }

  private func planDisplayName(_ raw: String?) -> String? {
    guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
    switch value.lowercased() {
    case "plus": return "Plus"
    case "pro": return "Pro"
    case "team": return "Team"
    case "business": return "Business"
    case "enterprise": return "Enterprise"
    case "free": return "Free"
    case "go": return "Go"
    default: return value
    }
  }

  public var autoImportSources: [AutoImportSource] {
    [
      AutoImportSource(
        id: "codex-default",
        title: String(localized: "Codex 기본 로그인 가져오기"),
        detail: "~/.codex/auth.json"
      ),
    ]
  }

  public func importAccount(from sourceID: String, context: ProviderContext) async throws -> ImportedAccount {
    guard sourceID == "codex-default" else {
      throw UsageProviderError.configuration(String(localized: "지원하지 않는 가져오기 원본입니다: \(sourceID)"))
    }
    let path = environment.resolvePath(Self.defaultAuthPath)
    guard let data = try? environment.readFile(path) else {
      throw UsageProviderError.configuration(String(localized: "Codex 자격 증명 파일을 찾지 못했습니다: \(Self.defaultAuthPath). `codex login` 후 다시 시도하세요."))
    }
    let auth = try CodexAuthParser.parse(data: data)
    let label = auth.accountEmail?.isEmpty == false ? "Codex \(auth.accountEmail!)" : String(localized: "Codex 계정")
    return ImportedAccount(
      suggestedLabel: label,
      options: ["authFilePath": Self.defaultAuthPath],
      credentials: AccountCredentials()
    )
  }
}
