import SwiftUI
import UsageCore

/// 아이콘 소스 한 종류를 그리는 렌더러. 새 아이콘 형식은 이 프로토콜 구현을 레지스트리에 등록한다.
public protocol IconRenderer {
  var id: String { get }
  func canRender(_ source: IconSource) -> Bool
  func render(_ source: IconSource, size: CGFloat, tint: Color) -> AnyView
}

public struct SymbolIconRenderer: IconRenderer {
  public let id = "symbol"

  public init() {}

  public func canRender(_ source: IconSource) -> Bool {
    if case .symbol = source { return true }
    return false
  }

  public func render(_ source: IconSource, size: CGFloat, tint: Color) -> AnyView {
    guard case .symbol(let name) = source else { return AnyView(EmptyView()) }
    return AnyView(
      Image(systemName: name)
        .resizable()
        .scaledToFit()
        .frame(width: size, height: size)
        .foregroundStyle(tint)
    )
  }
}

public struct AssetIconRenderer: IconRenderer {
  public let id = "asset"

  public init() {}

  public func canRender(_ source: IconSource) -> Bool {
    if case .asset = source { return true }
    return false
  }

  public func render(_ source: IconSource, size: CGFloat, tint: Color) -> AnyView {
    guard case .asset(let name) = source else { return AnyView(EmptyView()) }
    return AnyView(
      Image(name)
        .resizable()
        .scaledToFit()
        .frame(width: size, height: size)
        .foregroundStyle(tint)
    )
  }
}

public struct MonogramIconRenderer: IconRenderer {
  public let id = "monogram"

  public init() {}

  public func canRender(_ source: IconSource) -> Bool {
    if case .monogram = source { return true }
    return false
  }

  public func render(_ source: IconSource, size: CGFloat, tint: Color) -> AnyView {
    guard case .monogram(let text) = source else { return AnyView(EmptyView()) }
    return AnyView(
      Text(String(text.prefix(2)))
        .font(.system(size: size * 0.82, weight: .bold, design: .rounded))
        .foregroundStyle(tint)
        .frame(width: size, height: size)
    )
  }
}

public final class IconRendererRegistry: @unchecked Sendable {
  public static let shared = IconRendererRegistry(renderers: [
    SymbolIconRenderer(),
    AssetIconRenderer(),
    MonogramIconRenderer(),
  ])

  private let lock = NSLock()
  private var renderers: [any IconRenderer]

  public init(renderers: [any IconRenderer] = []) {
    self.renderers = renderers
  }

  public func register(_ renderer: any IconRenderer) {
    lock.lock()
    defer { lock.unlock() }
    if let index = renderers.firstIndex(where: { $0.id == renderer.id }) {
      renderers[index] = renderer
    } else {
      renderers.append(renderer)
    }
  }

  public func renderer(for source: IconSource) -> (any IconRenderer)? {
    lock.lock()
    defer { lock.unlock() }
    return renderers.first { $0.canRender(source) }
  }

  public func view(for source: IconSource, size: CGFloat, tint: Color) -> AnyView {
    if let renderer = renderer(for: source) {
      return renderer.render(source, size: size, tint: tint)
    }
    return AnyView(
      Image(systemName: "questionmark")
        .font(.system(size: size * 0.8, weight: .semibold))
        .foregroundStyle(tint)
        .frame(width: size, height: size)
    )
  }
}

public struct IconView: View {
  public let source: IconSource
  public let size: CGFloat
  public let tint: Color
  public let registry: IconRendererRegistry

  public init(
    source: IconSource,
    size: CGFloat = 16,
    tint: Color = .primary,
    registry: IconRendererRegistry = .shared
  ) {
    self.source = source
    self.size = size
    self.tint = tint
    self.registry = registry
  }

  public var body: some View {
    registry.view(for: source, size: size, tint: tint)
  }
}
