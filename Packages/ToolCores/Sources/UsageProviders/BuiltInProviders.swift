import Foundation
import UsageCore

public enum BuiltInProviders {
  public static func makeCatalog(environment: LocalEnvironment = .live) -> ProviderCatalog {
    ProviderCatalog(providers: [
      ClaudeStatusLineProvider(),
      OllamaCloudProvider(),
      CodexProvider(environment: environment),
      OpenCodeGoProvider(environment: environment),
    ])
  }

  public static func makeHTTPClient() -> URLSessionHTTPClient {
    URLSessionHTTPClient.makeDefault()
  }
}
