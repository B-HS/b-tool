import Foundation

public enum UsageFormatter {
  public static func percent(_ fraction: Double?) -> String {
    guard let fraction, fraction.isFinite else { return "—" }
    let scaled = (fraction * 100).rounded()
    let clamped = min(max(scaled, -9_999_999), 9_999_999)
    return "\(Int(clamped))%"
  }

  /// 상세 팝오버용 퍼센트. 타일은 정수 반올림(`percent`)을 쓰고,
  /// 상세에서는 원본 소수 정밀도를 최대 두 자리까지 유지한다(23.5%, 7.75%).
  public static func percentPrecise(_ fraction: Double?, maxFractionDigits: Int = 2) -> String {
    guard let fraction, fraction.isFinite else { return "—" }
    let scaled = min(max(fraction * 100, -9_999_999), 9_999_999)
    let formatter = NumberFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.numberStyle = .decimal
    formatter.usesGroupingSeparator = false
    formatter.minimumFractionDigits = 0
    formatter.maximumFractionDigits = max(0, maxFractionDigits)
    let text = formatter.string(from: NSNumber(value: scaled)) ?? String(scaled)
    return "\(text)%"
  }

  public static func resetCountdown(resetsAt: Date?, now: Date) -> String {
    guard let resetsAt else { return "" }
    let rawSeconds = resetsAt.timeIntervalSince(now)
    guard rawSeconds.isFinite else { return "" }
    let seconds = Int(min(max(rawSeconds.rounded(.down), -1), 9_999_999_999))
    if seconds <= 0 { return String(localized: "곧 초기화") }
    if seconds < 60 { return String(localized: "\(seconds)초 후") }
    let minutes = seconds / 60
    if minutes < 60 { return String(localized: "\(minutes)분 후") }
    let hours = minutes / 60
    let remainingMinutes = minutes % 60
    if hours < 24 {
      return remainingMinutes == 0 ? String(localized: "\(hours)시간 후") : String(localized: "\(hours)시간 \(remainingMinutes)분 후")
    }
    let days = hours / 24
    let remainingHours = hours % 24
    return remainingHours == 0 ? String(localized: "\(days)일 후") : String(localized: "\(days)일 \(remainingHours)시간 후")
  }

  public static func resetDescription(resetsAt: Date?, now: Date) -> String {
    let countdown = resetCountdown(resetsAt: resetsAt, now: now)
    if countdown.isEmpty || countdown == String(localized: "곧 초기화") { return countdown }
    return String(localized: "\(countdown) 초기화")
  }

  public static func relativeTime(since date: Date?, now: Date) -> String {
    guard let date else { return String(localized: "기록 없음") }
    let rawSeconds = now.timeIntervalSince(date)
    guard rawSeconds.isFinite else { return String(localized: "기록 없음") }
    let seconds = max(0, Int(min(rawSeconds, 9_999_999_999)))
    if seconds < 5 { return String(localized: "방금 전") }
    if seconds < 60 { return String(localized: "\(seconds)초 전") }
    let minutes = seconds / 60
    if minutes < 60 { return String(localized: "\(minutes)분 전") }
    let hours = minutes / 60
    if hours < 24 { return String(localized: "\(hours)시간 전") }
    return String(localized: "\(hours / 24)일 전")
  }

  public static func countdown(until date: Date?, now: Date) -> String {
    guard let date else { return "—" }
    let rawSeconds = date.timeIntervalSince(now)
    guard rawSeconds.isFinite else { return "—" }
    let seconds = Int(min(max(rawSeconds.rounded(.down), -1), 9_999_999_999))
    if seconds <= 0 { return String(localized: "곧 갱신") }
    if seconds < 60 { return String(localized: "\(seconds)초 후") }
    return String(localized: "\(seconds / 60)분 \(seconds % 60)초 후")
  }

  public static func clock(_ date: Date) -> String {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.dateFormat = "HH:mm"
    return formatter.string(from: date)
  }

  public static func amount(_ value: Double) -> String {
    guard value.isFinite else { return "—" }
    if value == value.rounded(), abs(value) < 9_000_000_000_000_000 {
      return String(Int(value))
    }
    let text = String(format: "%.2f", value)
    var trimmed = text
    while trimmed.hasSuffix("0") { trimmed.removeLast() }
    if trimmed.hasSuffix(".") { trimmed.removeLast() }
    return trimmed
  }

  public static func amount(_ value: Double, unit: String?) -> String {
    guard let unit, !unit.isEmpty else { return amount(value) }
    return "\(amount(value)) \(unit)"
  }
}
