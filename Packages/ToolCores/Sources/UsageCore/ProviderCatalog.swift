import Foundation

/// Provider 등록소. 런타임에 새 Provider를 등록할 수 있고 등록 순서를 유지한다.
public final class ProviderCatalog: @unchecked Sendable {
  private let lock = NSLock()
  private var providers: [ProviderID: any UsageProvider] = [:]
  private var order: [ProviderID] = []

  public init(providers: [any UsageProvider] = []) {
    for provider in providers {
      register(provider)
    }
  }

  public func register(_ provider: any UsageProvider) {
    lock.lock()
    defer { lock.unlock() }
    if providers[provider.descriptor.id] == nil {
      order.append(provider.descriptor.id)
    }
    providers[provider.descriptor.id] = provider
  }

  public func provider(for id: ProviderID) -> (any UsageProvider)? {
    lock.lock()
    defer { lock.unlock() }
    return providers[id]
  }

  public func importer(for id: ProviderID) -> (any AccountAutoImporting)? {
    provider(for: id) as? any AccountAutoImporting
  }

  public var allProviders: [any UsageProvider] {
    lock.lock()
    defer { lock.unlock() }
    return order.compactMap { providers[$0] }
  }

  public var descriptors: [ProviderDescriptor] {
    allProviders.map(\.descriptor)
  }
}
