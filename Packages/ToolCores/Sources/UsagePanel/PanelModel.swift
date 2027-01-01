import Foundation
import SwiftUI
import UsageCore

public enum CardStatusKind: Equatable {
  case ok
  case staleFailure
  case failure
  case loading
  case idle
}

public struct AccountCardModel: Identifiable, Equatable {
  public let id: AccountID
  public let account: ProviderAccount
  public let provider: ProviderDescriptor?
  public let usage: AccountUsage
  public let isLoading: Bool

  public init(account: ProviderAccount, provider: ProviderDescriptor?, usage: AccountUsage, isLoading: Bool) {
    self.id = account.id
    self.account = account
    self.provider = provider
    self.usage = usage
    self.isLoading = isLoading
  }

  public var primaryMetric: UsageMetric? {
    usage.snapshot?.primaryMetric
  }

  public var secondaryMetric: UsageMetric? {
    let candidates = usage.snapshot?.secondaryMetrics ?? []
    // 주 지표가 리셋/기간이 있는 한도 지표면, 보조 지표도 한도 지표만 고른다.
    // Ultra처럼 주간 한도만 있는 Claude에서 컨텍스트가 보조 지표로 끼어드는 것을 막는다.
    if let primary = primaryMetric, primary.window != nil || primary.resetsAt != nil {
      return candidates.first { $0.usedFraction != nil && ($0.window != nil || $0.resetsAt != nil) }
    }
    return candidates.first(where: { $0.usedFraction != nil })
  }

  public var detailMetrics: [UsageMetric] {
    usage.snapshot?.metrics ?? []
  }

  public var accent: RGBAColor {
    provider?.tint ?? RGBAColor(hex: 0x8E8E93)
  }

  public var providerName: String {
    provider?.displayName ?? account.providerID.rawValue
  }

  public var icon: IconSource {
    provider?.icon ?? .monogram(String(providerName.prefix(1)))
  }

  public var statusKind: CardStatusKind {
    if usage.failure != nil {
      return usage.snapshot != nil ? .staleFailure : .failure
    }
    if usage.snapshot != nil { return .ok }
    if isLoading { return .loading }
    return .idle
  }

  public var shortMessage: String {
    if let failure = usage.failure {
      switch failure.kind {
      case .authentication:
        return String(localized: "인증 필요")
      case .configuration:
        return String(localized: "설정 확인")
      case .rateLimited:
        return String(localized: "요청 한도")
      case .network:
        return String(localized: "네트워크 오류")
      case .server:
        return String(localized: "서버 오류")
      case .decoding:
        return String(localized: "응답 해석 실패")
      case .unsupported:
        return String(localized: "지원 안 됨")
      case .unknown:
        return String(localized: "오류")
      }
    }
    if isLoading { return String(localized: "확인 중") }
    if let snapshot = usage.snapshot, snapshot.metrics.isEmpty { return String(localized: "한도 정보 없음") }
    return String(localized: "대기 중")
  }
}

public struct PanelModel: Equatable {
  public let cards: [AccountCardModel]
  public let totalAccountCount: Int
  public let isRefreshing: Bool
  public let lastRefreshAt: Date?
  public let nextRefreshAt: Date?

  public init(
    cards: [AccountCardModel],
    totalAccountCount: Int,
    isRefreshing: Bool,
    lastRefreshAt: Date?,
    nextRefreshAt: Date?
  ) {
    self.cards = cards
    self.totalAccountCount = totalAccountCount
    self.isRefreshing = isRefreshing
    self.lastRefreshAt = lastRefreshAt
    self.nextRefreshAt = nextRefreshAt
  }

  public var hasAccounts: Bool {
    totalAccountCount > 0
  }
}

public enum PanelModelBuilder {
  public static func build(
    accounts: [ProviderAccount],
    descriptors: [ProviderDescriptor],
    usages: [AccountID: AccountUsage],
    isRefreshing: Bool,
    lastRefreshAt: Date?,
    nextRefreshAt: Date?
  ) -> PanelModel {
    var providerOrder: [ProviderID: Int] = [:]
    for (index, descriptor) in descriptors.enumerated() {
      providerOrder[descriptor.id] = index
    }
    var descriptorMap: [ProviderID: ProviderDescriptor] = [:]
    for descriptor in descriptors {
      descriptorMap[descriptor.id] = descriptor
    }

    let enabled = accounts.filter(\.isEnabled).sorted { lhs, rhs in
      let leftOrder = providerOrder[lhs.providerID] ?? Int.max
      let rightOrder = providerOrder[rhs.providerID] ?? Int.max
      if leftOrder != rightOrder { return leftOrder < rightOrder }
      if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
      return lhs.id.description < rhs.id.description
    }

    let cards = enabled.map { account -> AccountCardModel in
      let usage = usages[account.id] ?? AccountUsage(accountID: account.id, providerID: account.providerID)
      let isLoading = usage.isLoading || (isRefreshing && usage.snapshot == nil)
      return AccountCardModel(
        account: account,
        provider: descriptorMap[account.providerID],
        usage: usage,
        isLoading: isLoading
      )
    }

    return PanelModel(
      cards: cards,
      totalAccountCount: accounts.count,
      isRefreshing: isRefreshing,
      lastRefreshAt: lastRefreshAt,
      nextRefreshAt: nextRefreshAt
    )
  }
}

public enum PanelSizing {
  public static let tileIdealWidth: CGFloat = 132
  public static let refreshWidgetWidth: CGFloat = 44
  public static let emptyPromptWidth: CGFloat = 200
  public static let widgetSpacing: CGFloat = 6
  public static let outerPadding: CGFloat = 6

  public static func desiredWidth(
    cardCount: Int,
    leadingWidgetCount: Int = 0,
    trailingWidgetCount: Int = 1
  ) -> CGFloat {
    desiredWidth(
      cardCount: cardCount,
      leadingWidths: Array(repeating: 36, count: max(0, leadingWidgetCount)),
      trailingWidths: Array(repeating: refreshWidgetWidth, count: max(0, trailingWidgetCount))
    )
  }

  public static func desiredWidth(
    cardCount: Int,
    leadingWidths: [CGFloat],
    trailingWidths: [CGFloat]
  ) -> CGFloat {
    let extras = leadingWidths.reduce(0, +) + trailingWidths.reduce(0, +)
    let sideWidgetCount = leadingWidths.count + trailingWidths.count
    if cardCount == 0 {
      let itemCount = 1 + sideWidgetCount
      let gaps = CGFloat(max(0, itemCount - 1)) * widgetSpacing
      return outerPadding * 2 + emptyPromptWidth + extras + gaps
    }
    let tiles = CGFloat(cardCount) * tileIdealWidth
    let widgetCount = cardCount + sideWidgetCount
    let gaps = CGFloat(max(0, widgetCount - 1)) * widgetSpacing
    return outerPadding * 2 + tiles + gaps + extras
  }
}

public struct PanelActions {
  public var selectAccount: (AccountID) -> Void
  public var deselectAccount: () -> Void
  public var refreshNow: () -> Void
  public var openAccountManager: () -> Void
  public var makeDetailView: (AccountID) -> AnyView
  public var setPanelHeightOverride: (CGFloat?) -> Void
  public var setPanelHorizontalOffset: (CGFloat) -> Void

  public init(
    selectAccount: @escaping (AccountID) -> Void,
    deselectAccount: @escaping () -> Void,
    refreshNow: @escaping () -> Void,
    openAccountManager: @escaping () -> Void,
    makeDetailView: @escaping (AccountID) -> AnyView,
    setPanelHeightOverride: @escaping (CGFloat?) -> Void = { _ in },
    setPanelHorizontalOffset: @escaping (CGFloat) -> Void = { _ in }
  ) {
    self.selectAccount = selectAccount
    self.deselectAccount = deselectAccount
    self.refreshNow = refreshNow
    self.openAccountManager = openAccountManager
    self.makeDetailView = makeDetailView
    self.setPanelHeightOverride = setPanelHeightOverride
    self.setPanelHorizontalOffset = setPanelHorizontalOffset
  }
}

public struct WidgetContext {
  public let model: PanelModel
  public let actions: PanelActions
  public let theme: PanelTheme
  public let icons: IconRendererRegistry
  public let selectedAccountID: AccountID?
  public let now: Date
  public let panelHeight: CGFloat
  public let panelHeightOverride: CGFloat?
  public let panelDockHeight: CGFloat
  public let panelHorizontalOffset: CGFloat

  public init(
    model: PanelModel,
    actions: PanelActions,
    theme: PanelTheme,
    icons: IconRendererRegistry,
    selectedAccountID: AccountID?,
    now: Date,
    panelHeight: CGFloat = 52,
    panelHeightOverride: CGFloat? = nil,
    panelDockHeight: CGFloat = 0,
    panelHorizontalOffset: CGFloat = 0
  ) {
    self.model = model
    self.actions = actions
    self.theme = theme
    self.icons = icons
    self.selectedAccountID = selectedAccountID
    self.now = now
    self.panelHeight = panelHeight
    self.panelHeightOverride = panelHeightOverride
    self.panelDockHeight = panelDockHeight
    self.panelHorizontalOffset = panelHorizontalOffset
  }
}

public enum PanelSlot: String, CaseIterable, Sendable {
  case leading
  case main
  case trailing
}

/// 패널에 붙는 위젯. Provider와 무관한 새 로직(알림, 시계, 상태 표시 등)을 이 프로토콜로 추가한다.
public protocol PanelWidget {
  var id: String { get }
  var slot: PanelSlot { get }
  var priority: Int { get }
  /// 패널 폭 계산에 쓰는 고정 폭. nil이면 슬롯 기본값(leading 36, trailing 44)을 쓴다.
  var fixedWidth: CGFloat? { get }
  func makeView(context: WidgetContext) -> AnyView
}

public extension PanelWidget {
  var slot: PanelSlot { .main }
  var priority: Int { 0 }
  var fixedWidth: CGFloat? { nil }
}

public final class PanelWidgetRegistry: @unchecked Sendable {
  private struct Entry {
    let order: Int
    let widget: any PanelWidget
  }

  private let lock = NSLock()
  private var entries: [Entry] = []
  private var nextOrder = 0

  public init(widgets: [any PanelWidget] = []) {
    for widget in widgets {
      register(widget)
    }
  }

  public func register(_ widget: any PanelWidget) {
    lock.lock()
    defer { lock.unlock() }
    if let index = entries.firstIndex(where: { $0.widget.id == widget.id }) {
      entries[index] = Entry(order: entries[index].order, widget: widget)
    } else {
      entries.append(Entry(order: nextOrder, widget: widget))
      nextOrder += 1
    }
  }

  public func widgets(in slot: PanelSlot) -> [any PanelWidget] {
    lock.lock()
    defer { lock.unlock() }
    return entries
      .filter { $0.widget.slot == slot }
      .sorted { left, right in
        if left.widget.priority != right.widget.priority {
          return left.widget.priority < right.widget.priority
        }
        return left.order < right.order
      }
      .map(\.widget)
  }

  public var allWidgets: [any PanelWidget] {
    PanelSlot.allCases.flatMap { widgets(in: $0) }
  }

  public func widget(id: String) -> (any PanelWidget)? {
    lock.lock()
    defer { lock.unlock() }
    return entries.first { $0.widget.id == id }?.widget
  }
}
