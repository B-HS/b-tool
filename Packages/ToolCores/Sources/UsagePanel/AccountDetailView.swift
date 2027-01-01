import SwiftUI
import UsageCore

public struct AccountDetailContainer: View {
  @ObservedObject private var appState: AppState
  private let accountID: AccountID
  private let refreshNow: () -> Void
  private let theme: PanelTheme
  private let icons: IconRendererRegistry
  private let sections: DetailSectionRegistry

  public init(
    appState: AppState,
    accountID: AccountID,
    refreshNow: @escaping () -> Void,
    theme: PanelTheme = .dock,
    icons: IconRendererRegistry = .shared,
    sections: DetailSectionRegistry = .shared
  ) {
    self.appState = appState
    self.accountID = accountID
    self.refreshNow = refreshNow
    self.theme = theme
    self.icons = icons
    self.sections = sections
  }

  public var body: some View {
    if let card = appState.card(for: accountID) {
      AccountDetailView(card: card, refreshNow: refreshNow, theme: theme, icons: icons, sections: sections)
    } else {
      Text("계정을 찾을 수 없습니다.")
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(20)
    }
  }
}

public struct AccountDetailView: View {
  let card: AccountCardModel
  let refreshNow: () -> Void
  let theme: PanelTheme
  let icons: IconRendererRegistry
  let sections: DetailSectionRegistry

  public var body: some View {
    TimelineView(.periodic(from: .now, by: 1)) { timeline in
      VStack(alignment: .leading, spacing: 12) {
        header
        if let failure = card.usage.failure {
          failureBox(failure)
        }
        if let snapshot = card.usage.snapshot {
          if snapshot.metrics.isEmpty {
            Text("이 계정에는 표시할 사용량 한도가 없습니다.")
              .font(.callout)
              .foregroundStyle(.secondary)
          } else {
            VStack(alignment: .leading, spacing: 11) {
              ForEach(snapshot.metrics) { metric in
                metricRow(metric, now: timeline.date)
              }
            }
          }
        } else if card.isLoading {
          HStack(spacing: 8) {
            ProgressView().controlSize(.small)
            Text("사용량을 확인하는 중입니다…")
              .font(.callout)
              .foregroundStyle(.secondary)
          }
        }
        let registeredSections = sections.sections
        if !registeredSections.isEmpty {
          let sectionContext = DetailSectionContext(card: card, theme: theme, icons: icons, now: timeline.date)
          VStack(alignment: .leading, spacing: 10) {
            ForEach(Array(registeredSections.enumerated()), id: \.element.id) { _, section in
              section.makeView(context: sectionContext)
            }
          }
        }
        Divider()
        footer(now: timeline.date)
      }
      .padding(14)
      .frame(width: 330, alignment: .leading)
    }
  }

  private var header: some View {
    HStack(alignment: .center, spacing: 10) {
      ProviderBadge(icon: card.icon, tint: card.accent, size: 34, registry: icons, dimmed: card.usage.failure != nil)
      VStack(alignment: .leading, spacing: 2) {
        Text(card.account.label)
          .font(.headline)
          .lineLimit(1)
        HStack(spacing: 6) {
          Text(card.providerName)
            .font(.caption)
            .foregroundStyle(.secondary)
          if let plan = card.usage.snapshot?.planName, !plan.isEmpty {
            StatusPill(text: plan, color: theme.success)
          }
        }
      }
      Spacer(minLength: 0)
      if card.usage.failure != nil {
        Image(systemName: "exclamationmark.triangle.fill")
          .foregroundStyle(theme.warning)
      }
    }
  }

  private func failureBox(_ failure: UsageFailure) -> some View {
    let tone = failure.kind == .authentication ? theme.warning : theme.critical
    return HStack(alignment: .top, spacing: 8) {
      Image(systemName: "exclamationmark.triangle.fill")
        .font(.system(size: 12))
        .foregroundStyle(tone)
      VStack(alignment: .leading, spacing: 2) {
        Text(failure.kind == .authentication ? "인증이 필요합니다" : "사용량을 갱신하지 못했습니다")
          .font(.caption.weight(.semibold))
        Text(failure.message)
          .font(.caption)
          .foregroundStyle(.secondary)
          .fixedSize(horizontal: false, vertical: true)
        if card.usage.snapshot != nil {
          Text("마지막 성공 값을 대신 표시합니다.")
            .font(.caption2)
            .foregroundStyle(.tertiary)
        }
      }
    }
    .padding(9)
    .frame(maxWidth: .infinity, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(tone.opacity(0.11)))
  }

  private func metricRow(_ metric: UsageMetric, now: Date) -> some View {
    let tint = Color(rgba: card.accent)
    let hasFraction = metric.usedFraction != nil
    let color = MetricPalette.fillColor(fraction: metric.usedFraction, tint: tint, theme: theme)
    return VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .firstTextBaseline) {
        Text(metric.title)
          .font(.system(size: 12, weight: .medium))
        Spacer()
        if hasFraction {
          Text(UsageFormatter.percentPrecise(metric.usedFraction))
            .font(.system(size: 12, weight: .semibold))
            .monospacedDigit()
        }
      }
      if hasFraction {
        MetricBar(fraction: metric.usedFraction, color: color, track: theme.track, height: 5)
      }
      if metric.detail != nil || metric.resetsAt != nil {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
          if let detail = metric.detail, !detail.isEmpty {
            Text(detail)
              .font(.caption2)
              .foregroundStyle(.secondary)
              .lineLimit(1)
          }
          Spacer(minLength: 0)
          if let resetsAt = metric.resetsAt {
            Text(UsageFormatter.resetDescription(resetsAt: resetsAt, now: now))
              .font(.caption2)
              .foregroundStyle(.tertiary)
              .lineLimit(1)
          }
        }
      }
    }
  }

  private func footer(now: Date) -> some View {
    HStack(alignment: .center, spacing: 8) {
      VStack(alignment: .leading, spacing: 1) {
        if let success = card.usage.lastSuccessAt {
          Text("마지막 성공 \(UsageFormatter.relativeTime(since: success, now: now))")
        } else {
          Text("성공 기록 없음")
        }
        if let attempt = card.usage.lastAttemptAt {
          Text("마지막 시도 \(UsageFormatter.clock(attempt))")
            .font(.caption2)
            .foregroundStyle(.tertiary)
        }
      }
      .font(.caption2)
      .foregroundStyle(.secondary)
      Spacer()
      Button(action: { refreshNow() }) {
        Label(String(localized: "새로고침"), systemImage: "arrow.clockwise")
      }
      .controlSize(.small)
    }
  }
}
