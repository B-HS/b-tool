import Foundation
import SwiftUI
import UsageCore

public struct DetailSectionContext {
  public let card: AccountCardModel
  public let theme: PanelTheme
  public let icons: IconRendererRegistry
  public let now: Date

  public init(card: AccountCardModel, theme: PanelTheme, icons: IconRendererRegistry, now: Date) {
    self.card = card
    self.theme = theme
    self.icons = icons
    self.now = now
  }
}

/// 계정 상세 팝오버에 추가 섹션을 붙이는 위젯. Provider나 패널 위젯과 무관한 정보를 넓힐 때 사용한다.
public protocol AccountDetailSection {
  var id: String { get }
  var priority: Int { get }
  func makeView(context: DetailSectionContext) -> AnyView
}

public extension AccountDetailSection {
  var priority: Int { 0 }
}

public final class DetailSectionRegistry: @unchecked Sendable {
  public static let shared = DetailSectionRegistry()

  private struct Entry {
    let order: Int
    let section: any AccountDetailSection
  }

  private let lock = NSLock()
  private var entries: [Entry] = []
  private var nextOrder = 0

  public init(sections: [any AccountDetailSection] = []) {
    for section in sections {
      register(section)
    }
  }

  public func register(_ section: any AccountDetailSection) {
    lock.lock()
    defer { lock.unlock() }
    if let index = entries.firstIndex(where: { $0.section.id == section.id }) {
      entries[index] = Entry(order: entries[index].order, section: section)
    } else {
      entries.append(Entry(order: nextOrder, section: section))
      nextOrder += 1
    }
  }

  public var sections: [any AccountDetailSection] {
    lock.lock()
    defer { lock.unlock() }
    return entries
      .sorted { left, right in
        if left.section.priority != right.section.priority {
          return left.section.priority < right.section.priority
        }
        return left.order < right.order
      }
      .map(\.section)
  }
}
