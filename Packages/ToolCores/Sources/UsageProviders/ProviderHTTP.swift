import Foundation
import UsageCore

enum ProviderHTTP {
  static func defaultHeaders(userAgent: String) -> [String: String] {
    [
      "Accept": "application/json",
      "User-Agent": userAgent,
    ]
  }

  static func message(from response: HTTPResponse, limit: Int = 240) -> String {
    var text = ""
    if let object = try? JSONSerialization.jsonObject(with: response.body) as? [String: Any] {
      if let error = object["error"] as? [String: Any] {
        if let message = error["message"] as? String, !message.isEmpty {
          text = message
        } else if let type = error["type"] as? String, !type.isEmpty {
          text = type
        }
      } else if let error = object["error"] as? String, !error.isEmpty {
        text = error
      } else if let message = object["message"] as? String, !message.isEmpty {
        text = message
      } else if let detail = object["detail"] as? String, !detail.isEmpty {
        text = detail
      }
    }
    if text.isEmpty {
      let body = response.bodyText.trimmingCharacters(in: .whitespacesAndNewlines)
      text = body.isEmpty ? String(localized: "응답 본문 없음") : body.replacingOccurrences(of: "\n", with: " ")
    }
    return truncate(redact(text), limit: limit)
  }

  static func redact(_ text: String) -> String {
    var result = text
    let patterns = [
      #"sk-ant-[A-Za-z0-9_\-]{6,}"#,
      #"oc_sk_[A-Za-z0-9_\-]{6,}"#,
      #"sk-[A-Za-z0-9_\-]{12,}"#,
      #"(?i)\bbearer\s+[A-Za-z0-9._\-]{8,}"#,
    ]
    for pattern in patterns {
      result = result.replacingOccurrences(of: pattern, with: "[redacted]", options: .regularExpression)
    }
    return result
  }

  static func truncate(_ text: String, limit: Int) -> String {
    guard text.count > limit else { return text }
    return String(text.prefix(limit)) + "…"
  }

  static func retryAfter(from response: HTTPResponse, now: Date) -> TimeInterval? {
    guard let raw = response.header("retry-after")?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
      return nil
    }
    if let seconds = TimeInterval(raw) {
      return max(0, seconds)
    }
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(secondsFromGMT: 0)
    formatter.dateFormat = "EEE',' dd MMM yyyy HH':'mm':'ss z"
    if let date = formatter.date(from: raw) {
      return max(0, date.timeIntervalSince(now))
    }
    return nil
  }

  /// 공통 상태 코드 오류 변환. 401/403은 인증 오류, 429는 요청 한도 오류로 다룬다.
  static func checkStatus(
    _ response: HTTPResponse,
    providerName: String,
    now: Date,
    authenticationMessage: String? = nil,
    forbiddenMessage: String? = nil
  ) throws -> UsageProviderError? {
    switch response.statusCode {
    case 200..<300:
      return nil
    case 401:
      return .authentication(authenticationMessage ?? String(localized: "\(providerName) 인증에 실패했습니다(HTTP 401). 자격 증명을 확인하세요."))
    case 403:
      return .authentication(forbiddenMessage ?? String(localized: "\(providerName) 접근이 거부되었습니다(HTTP 403). \(message(from: response))"))
    case 429:
      return .rateLimited(message: message(from: response), retryAfter: retryAfter(from: response, now: now))
    default:
      return .server(status: response.statusCode, message: message(from: response))
    }
  }
}

struct FlexibleDouble: Decodable, Equatable, Sendable {
  let value: Double

  init(_ value: Double) {
    self.value = value
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()
    if let double = try? container.decode(Double.self) {
      self.value = double
      return
    }
    if let string = try? container.decode(String.self), let double = Double(string) {
      self.value = double
      return
    }
    throw DecodingError.typeMismatch(
      Double.self,
      DecodingError.Context(codingPath: decoder.codingPath, debugDescription: String(localized: "숫자 또는 숫자 문자열이 아닙니다"))
    )
  }
}

struct FlexibleString: Decodable, Equatable, Sendable {
  let value: String

  init(_ value: String) {
    self.value = value
  }

  init(from decoder: Decoder) throws {
    let container = try decoder.singleValueContainer()
    if let string = try? container.decode(String.self) {
      self.value = string
      return
    }
    if let double = try? container.decode(Double.self) {
      self.value = UsageFormatter.amount(double)
      return
    }
    if let bool = try? container.decode(Bool.self) {
      self.value = String(bool)
      return
    }
    throw DecodingError.typeMismatch(
      String.self,
      DecodingError.Context(codingPath: decoder.codingPath, debugDescription: String(localized: "문자열이나 숫자가 아닙니다"))
    )
  }
}

enum JSONValue {
  static func double(_ value: Any?) -> Double? {
    if let number = value as? NSNumber {
      return number.doubleValue
    }
    if let string = value as? String {
      return Double(string.trimmingCharacters(in: .whitespacesAndNewlines))
    }
    return nil
  }

  static func string(_ value: Any?) -> String? {
    value as? String
  }

  static func bool(_ value: Any?) -> Bool? {
    if let number = value as? NSNumber { return number.boolValue }
    if let string = value as? String {
      switch string.lowercased() {
      case "true", "1", "yes": return true
      case "false", "0", "no": return false
      default: return nil
      }
    }
    return nil
  }
}

func usdText(_ value: Double) -> String {
  String(format: "$%.2f", value)
}
