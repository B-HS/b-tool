import Foundation

public struct HTTPRequest: Sendable {
  public var url: URL
  public var method: String
  public var headers: [String: String]
  public var body: Data?
  public var timeout: TimeInterval

  public init(
    url: URL,
    method: String = "GET",
    headers: [String: String] = [:],
    body: Data? = nil,
    timeout: TimeInterval = 20
  ) {
    self.url = url
    self.method = method
    self.headers = headers
    self.body = body
    self.timeout = timeout
  }
}

public struct HTTPResponse: Sendable {
  public let statusCode: Int
  private let headerStorage: [String: String]
  public let body: Data

  public init(statusCode: Int, headers: [String: String] = [:], body: Data = Data()) {
    self.statusCode = statusCode
    var normalized: [String: String] = [:]
    for (key, value) in headers {
      normalized[key.lowercased()] = value
    }
    self.headerStorage = normalized
    self.body = body
  }

  public var headers: [String: String] {
    headerStorage
  }

  public func header(_ name: String) -> String? {
    headerStorage[name.lowercased()]
  }

  public var bodyText: String {
    String(data: body, encoding: .utf8) ?? ""
  }

  public func decodeJSON<T: Decodable>(_ type: T.Type, using decoder: JSONDecoder = JSONDecoder()) throws -> T {
    try decoder.decode(type, from: body)
  }
}

public protocol HTTPClient: Sendable {
  func send(_ request: HTTPRequest) async throws -> HTTPResponse
}
