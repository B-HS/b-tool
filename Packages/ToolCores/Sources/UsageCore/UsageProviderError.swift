import Foundation

public enum UsageProviderError: Error, Equatable, Sendable, LocalizedError {
  case configuration(String)
  case authentication(String)
  case network(String)
  case rateLimited(message: String, retryAfter: TimeInterval?)
  case server(status: Int, message: String)
  case decoding(String)
  case unsupported(String)

  public var failureKind: UsageFailureKind {
    switch self {
    case .configuration:
      return .configuration
    case .authentication:
      return .authentication
    case .network:
      return .network
    case .rateLimited:
      return .rateLimited
    case .server:
      return .server
    case .decoding:
      return .decoding
    case .unsupported:
      return .unsupported
    }
  }

  public var message: String {
    switch self {
    case .configuration(let text):
      return text
    case .authentication(let text):
      return text
    case .network(let text):
      return text
    case .rateLimited(let message, let retryAfter):
      if let retryAfter {
        return String(localized: "요청 한도에 도달했습니다. \(Int(retryAfter.rounded(.up)))초 후 다시 시도하세요. \(message)")
      }
      return String(localized: "요청 한도에 도달했습니다. \(message)")
    case .server(let status, let message):
      return String(localized: "서버 오류 (HTTP \(status)): \(message)")
    case .decoding(let text):
      return String(localized: "응답을 해석하지 못했습니다: \(text)")
    case .unsupported(let text):
      return text
    }
  }

  public var errorDescription: String? {
    message
  }
}
