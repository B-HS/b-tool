import Foundation
import UsageCore

/// 요청한 HTTPS 호스트와 같은 호스트로의 리디렉션만 허용한다.
public final class RedirectPolicy: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
  public override init() {
    super.init()
  }

  public static func isAllowedRedirect(from original: URL, to target: URL) -> Bool {
    guard original.scheme?.lowercased() == "https", target.scheme?.lowercased() == "https" else {
      return false
    }
    guard let originalHost = original.host?.lowercased(),
          let targetHost = target.host?.lowercased(),
          originalHost == targetHost,
          original.port == target.port else {
      return false
    }
    return true
  }

  public func urlSession(
    _ session: URLSession,
    task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    guard let original = task.originalRequest?.url,
          let target = request.url,
          Self.isAllowedRedirect(from: original, to: target) else {
      completionHandler(nil)
      return
    }
    completionHandler(request)
  }
}

public final class URLSessionHTTPClient: HTTPClient, @unchecked Sendable {
  private let session: URLSession

  public init(session: URLSession) {
    self.session = session
  }

  public static func makeDefault() -> URLSessionHTTPClient {
    let configuration = URLSessionConfiguration.ephemeral
    configuration.timeoutIntervalForRequest = 20
    configuration.timeoutIntervalForResource = 40
    configuration.httpCookieStorage = nil
    configuration.httpShouldSetCookies = false
    configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
    configuration.waitsForConnectivity = false
    let delegate = RedirectPolicy()
    let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
    return URLSessionHTTPClient(session: session)
  }

  public func send(_ request: HTTPRequest) async throws -> HTTPResponse {
    var urlRequest = URLRequest(
      url: request.url,
      cachePolicy: .reloadIgnoringLocalAndRemoteCacheData,
      timeoutInterval: request.timeout
    )
    urlRequest.httpMethod = request.method
    for (name, value) in request.headers {
      urlRequest.setValue(value, forHTTPHeaderField: name)
    }
    urlRequest.httpBody = request.body

    let (data, response) = try await session.data(for: urlRequest)
    guard let http = response as? HTTPURLResponse else {
      throw UsageProviderError.network(String(localized: "HTTP 응답을 받지 못했습니다"))
    }
    var headers: [String: String] = [:]
    for (key, value) in http.allHeaderFields {
      guard let name = key as? String else { continue }
      if let text = value as? String {
        headers[name] = text
      } else {
        headers[name] = String(describing: value)
      }
    }
    return HTTPResponse(statusCode: http.statusCode, headers: headers, body: data)
  }
}
