import SwiftUI
import UsageCore

public struct AccountsPanelWidget: PanelWidget {
  public let id = "accounts"
  public let slot: PanelSlot = .main
  public let priority = 0

  public init() {}

  public func makeView(context: WidgetContext) -> AnyView {
    AnyView(AccountsWidgetView(context: context))
  }
}

struct AccountsWidgetView: View {
  let context: WidgetContext

  var body: some View {
    if context.model.cards.isEmpty {
      EmptyAccountsPromptView(context: context)
    } else {
      HStack(spacing: context.theme.tileSpacing) {
        ForEach(context.model.cards) { card in
          AccountTileView(card: card, context: context)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}

struct EmptyAccountsPromptView: View {
  let context: WidgetContext

  var body: some View {
    Button(action: { context.actions.openAccountManager() }) {
      HStack(spacing: 7) {
        Image(systemName: context.model.totalAccountCount == 0 ? "plus.circle.fill" : "exclamationmark.circle")
          .font(.system(size: 14, weight: .semibold))
          .foregroundStyle(context.theme.primaryText)
        VStack(alignment: .leading, spacing: 0) {
          Text(context.model.totalAccountCount == 0 ? "계정을 추가하세요" : "모든 계정이 비활성화됨")
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(context.theme.primaryText)
          Text(context.model.totalAccountCount == 0 ? "Claude · Ollama · Codex · OpenCode" : "계정 관리에서 다시 켤 수 있습니다")
            .font(.system(size: 8))
            .foregroundStyle(context.theme.tertiaryText)
        }
        Spacer(minLength: 0)
      }
      .padding(.horizontal, 9)
      .padding(.vertical, 4)
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      .background(
        RoundedRectangle(cornerRadius: context.theme.tileCornerRadius, style: .continuous)
          .fill(context.theme.tileBackground)
      )
      .overlay(
        RoundedRectangle(cornerRadius: context.theme.tileCornerRadius, style: .continuous)
          .strokeBorder(context.theme.tileBorder, lineWidth: 0.7)
      )
      .contentShape(RoundedRectangle(cornerRadius: context.theme.tileCornerRadius, style: .continuous))
    }
    .buttonStyle(.plain)
  }
}

struct AccountTileView: View {
  let card: AccountCardModel
  let context: WidgetContext
  @State private var isHovering = false

  private var isSelected: Bool {
    context.selectedAccountID == card.id
  }

  private var popoverBinding: Binding<Bool> {
    Binding(
      get: { context.selectedAccountID == card.id },
      set: { newValue in
        if !newValue, context.selectedAccountID == card.id {
          context.actions.deselectAccount()
        }
      }
    )
  }

  var body: some View {
    GeometryReader { proxy in
      let compact = proxy.size.height < 46
      Button(action: { context.actions.selectAccount(card.id) }) {
        tileContent(compact: compact)
      }
      .buttonStyle(.plain)
      .onHover { isHovering = $0 }
      .help(tooltipText)
      .popover(isPresented: popoverBinding, arrowEdge: .bottom) {
        context.actions.makeDetailView(card.id)
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
    }
  }

  @ViewBuilder
  private func tileContent(compact: Bool) -> some View {
    let theme = context.theme
    let tint = Color(rgba: card.accent)
    let stale = card.usage.failure != nil

    HStack(spacing: compact ? 6 : 7) {
      ZStack(alignment: .bottomTrailing) {
        ProviderBadge(
          icon: card.icon,
          tint: card.accent,
          size: compact ? 22 : 26,
          registry: context.icons,
          dimmed: stale
        )
        if let failure = card.usage.failure {
          Circle()
            .fill(failure.kind == .authentication ? theme.warning : theme.critical)
            .frame(width: compact ? 7 : 8, height: compact ? 7 : 8)
            .overlay(Circle().stroke(Color.black.opacity(0.35), lineWidth: 0.6))
            .offset(x: 2, y: 2)
        }
      }
      if compact {
        compactDetails(theme: theme, tint: tint, stale: stale)
      } else {
        regularDetails(theme: theme, tint: tint, stale: stale)
      }
    }
    .padding(.horizontal, compact ? 6 : 7)
    .padding(.vertical, compact ? 2 : 3)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    .background(
      RoundedRectangle(cornerRadius: theme.tileCornerRadius, style: .continuous)
        .fill(isSelected || isHovering ? theme.tileBackgroundHover : theme.tileBackground)
    )
    .overlay(
      RoundedRectangle(cornerRadius: theme.tileCornerRadius, style: .continuous)
        .strokeBorder(isSelected ? tint.opacity(0.75) : theme.tileBorder, lineWidth: isSelected ? 1.2 : 0.7)
    )
    .contentShape(RoundedRectangle(cornerRadius: theme.tileCornerRadius, style: .continuous))
  }

  @ViewBuilder
  private func regularDetails(theme: PanelTheme, tint: Color, stale: Bool) -> some View {
    VStack(alignment: .leading, spacing: 2) {
      HStack(spacing: 4) {
        Text(card.account.label)
          .font(.system(size: 10.5, weight: .semibold))
          .foregroundStyle(theme.primaryText)
          .lineLimit(1)
        Spacer(minLength: 0)
        if card.usage.hasStaleSnapshot {
          Image(systemName: "exclamationmark.triangle.fill")
            .font(.system(size: 7.5))
            .foregroundStyle(theme.warning)
        }
      }
      if let primary = card.primaryMetric {
        metricLine(primary, isPrimary: true, tint: tint, theme: theme, stale: stale)
        if let secondary = card.secondaryMetric {
          metricLine(secondary, isPrimary: false, tint: tint, theme: theme, stale: stale)
        } else if let detail = primary.detail, !detail.isEmpty {
          Text(detail)
            .font(.system(size: 8.5))
            .foregroundStyle(theme.tertiaryText)
            .lineLimit(1)
        } else if stale {
          Text(card.shortMessage)
            .font(.system(size: 8.5, weight: .medium))
            .foregroundStyle(theme.warning)
            .lineLimit(1)
        } else if let fetchedAt = card.usage.snapshot?.fetchedAt {
          Text("\(UsageFormatter.clock(fetchedAt)) 갱신")
            .font(.system(size: 8.5))
            .foregroundStyle(theme.tertiaryText)
            .lineLimit(1)
        }
      } else {
        Text(card.isLoading ? String(localized: "확인 중…") : card.shortMessage)
          .font(.system(size: 9, weight: .medium))
          .foregroundStyle(stale ? theme.warning : theme.secondaryText)
          .lineLimit(1)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  @ViewBuilder
  private func compactDetails(theme: PanelTheme, tint: Color, stale: Bool) -> some View {
    VStack(alignment: .leading, spacing: 1.5) {
      HStack(spacing: 4) {
        Text(card.account.label)
          .font(.system(size: 9.5, weight: .semibold))
          .foregroundStyle(theme.primaryText)
          .lineLimit(1)
        Spacer(minLength: 0)
        if card.usage.hasStaleSnapshot {
          Image(systemName: "exclamationmark.triangle.fill")
            .font(.system(size: 7))
            .foregroundStyle(theme.warning)
        }
        if let primary = card.primaryMetric {
          Text(UsageFormatter.percent(primary.usedFraction))
            .font(.system(size: 9.5, weight: .bold))
            .monospacedDigit()
            .foregroundStyle(theme.primaryText)
        }
      }
      if let primary = card.primaryMetric {
        MetricBar(
          fraction: primary.usedFraction,
          color: MetricPalette.fillColor(fraction: primary.usedFraction, tint: tint, theme: theme),
          track: theme.track,
          height: 3
        )
        .opacity(stale ? 0.55 : 1)
        if let secondary = card.secondaryMetric {
          MetricBar(
            fraction: secondary.usedFraction,
            color: MetricPalette.fillColor(fraction: secondary.usedFraction, tint: tint, theme: theme).opacity(0.75),
            track: theme.track,
            height: 2
          )
          .opacity(stale ? 0.55 : 1)
        } else {
          Text(compactSubtitle(primary: primary, stale: stale))
            .font(.system(size: 7.5))
            .foregroundStyle(stale ? theme.warning : theme.tertiaryText)
            .lineLimit(1)
        }
      } else {
        Text(card.isLoading ? String(localized: "확인 중…") : card.shortMessage)
          .font(.system(size: 8, weight: .medium))
          .foregroundStyle(stale ? theme.warning : theme.secondaryText)
          .lineLimit(1)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  private func compactSubtitle(primary: UsageMetric, stale: Bool) -> String {
    if let detail = primary.detail, !detail.isEmpty {
      return detail
    }
    if stale {
      return card.shortMessage
    }
    if let fetchedAt = card.usage.snapshot?.fetchedAt {
      return String(localized: "\(UsageFormatter.clock(fetchedAt)) 갱신")
    }
    return ""
  }

  @ViewBuilder
  private func metricLine(
    _ metric: UsageMetric,
    isPrimary: Bool,
    tint: Color,
    theme: PanelTheme,
    stale: Bool
  ) -> some View {
    let color = MetricPalette.fillColor(fraction: metric.usedFraction, tint: tint, theme: theme)
    HStack(spacing: 4) {
      MetricBar(
        fraction: metric.usedFraction,
        color: color,
        track: theme.track,
        height: isPrimary ? 3.5 : 2.5
      )
      .opacity(stale ? 0.55 : 1)
      Text(UsageFormatter.percent(metric.usedFraction))
        .font(.system(size: isPrimary ? 9.5 : 8.5, weight: isPrimary ? .semibold : .regular))
        .monospacedDigit()
        .foregroundStyle(isPrimary ? theme.primaryText : theme.secondaryText)
        .frame(width: 28, alignment: .trailing)
    }
  }

  private var tooltipText: String {
    var lines: [String] = ["\(card.providerName) · \(card.account.label)"]
    if let plan = card.usage.snapshot?.planName, !plan.isEmpty {
      lines.append(String(localized: "모델/플랜: \(plan)"))
    }
    if let snapshot = card.usage.snapshot {
      for metric in snapshot.metrics {
        var line = "\(metric.title): \(UsageFormatter.percent(metric.usedFraction))"
        if let detail = metric.detail, !detail.isEmpty { line += " (\(detail))" }
        if let resetsAt = metric.resetsAt {
          line += " · \(UsageFormatter.resetCountdown(resetsAt: resetsAt, now: context.now))"
        }
        lines.append(line)
      }
      if snapshot.metrics.isEmpty {
        lines.append(String(localized: "표시할 한도 정보가 없습니다."))
      }
    } else if let failure = card.usage.failure {
      lines.append(String(localized: "오류: \(failure.message)"))
    } else if card.isLoading {
      lines.append(String(localized: "사용량을 확인하는 중입니다…"))
    } else {
      lines.append(String(localized: "아직 조회하지 않았습니다."))
    }
    if let failure = card.usage.failure, card.usage.snapshot != nil {
      lines.append(String(localized: "최근 오류: \(failure.message)"))
    }
    if let success = card.usage.lastSuccessAt {
      lines.append(String(localized: "마지막 성공: \(UsageFormatter.relativeTime(since: success, now: context.now))"))
    }
    lines.append(String(localized: "클릭하면 상세 사용량을 봅니다."))
    return lines.joined(separator: "\n")
  }
}
