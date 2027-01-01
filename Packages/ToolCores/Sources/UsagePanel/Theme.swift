import SwiftUI
import UsageCore

public extension Color {
  init(rgba: RGBAColor) {
    self.init(.sRGB, red: rgba.red, green: rgba.green, blue: rgba.blue, opacity: rgba.alpha)
  }
}

/// 패널과 설정 화면이 공유하는 시각 토큰. 새 테마는 이 구조체 값만 바꿔 등록한다.
public struct PanelTheme {
  public var tileBackground: Color
  public var tileBackgroundHover: Color
  public var tileBorder: Color
  public var primaryText: Color
  public var secondaryText: Color
  public var tertiaryText: Color
  public var track: Color
  public var warning: Color
  public var critical: Color
  public var success: Color
  public var panelCornerRadius: CGFloat
  public var tileCornerRadius: CGFloat
  public var tileSpacing: CGFloat
  public var outerPadding: CGFloat

  public init(
    tileBackground: Color,
    tileBackgroundHover: Color,
    tileBorder: Color,
    primaryText: Color,
    secondaryText: Color,
    tertiaryText: Color,
    track: Color,
    warning: Color,
    critical: Color,
    success: Color,
    panelCornerRadius: CGFloat,
    tileCornerRadius: CGFloat,
    tileSpacing: CGFloat,
    outerPadding: CGFloat
  ) {
    self.tileBackground = tileBackground
    self.tileBackgroundHover = tileBackgroundHover
    self.tileBorder = tileBorder
    self.primaryText = primaryText
    self.secondaryText = secondaryText
    self.tertiaryText = tertiaryText
    self.track = track
    self.warning = warning
    self.critical = critical
    self.success = success
    self.panelCornerRadius = panelCornerRadius
    self.tileCornerRadius = tileCornerRadius
    self.tileSpacing = tileSpacing
    self.outerPadding = outerPadding
  }

  public static let dock = PanelTheme(
    tileBackground: Color.primary.opacity(0.055),
    tileBackgroundHover: Color.primary.opacity(0.12),
    tileBorder: Color.primary.opacity(0.08),
    primaryText: Color.primary,
    secondaryText: Color.primary.opacity(0.72),
    tertiaryText: Color.primary.opacity(0.48),
    track: Color.primary.opacity(0.14),
    warning: Color(red: 1.0, green: 0.68, blue: 0.0),
    critical: Color(red: 1.0, green: 0.32, blue: 0.28),
    success: Color(red: 0.2, green: 0.78, blue: 0.45),
    panelCornerRadius: 20,
    tileCornerRadius: 12,
    tileSpacing: 6,
    outerPadding: 6
  )
}

public enum MetricPalette {
  public static func fillColor(fraction: Double?, tint: Color, theme: PanelTheme) -> Color {
    guard let fraction else { return theme.secondaryText.opacity(0.35) }
    if fraction >= 0.9 { return theme.critical }
    if fraction >= 0.75 { return theme.warning }
    return tint
  }
}
