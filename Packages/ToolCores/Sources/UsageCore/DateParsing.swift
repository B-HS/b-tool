import Foundation

public enum FlexibleISO8601 {
  /// fractional seconds와 오프셋을 포함할 수 있는 ISO 8601 문자열을 관대하게 해석한다.
  public static func date(from string: String) -> Date? {
    let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !trimmed.isEmpty else { return nil }

    let fractional = ISO8601DateFormatter()
    fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = fractional.date(from: trimmed) {
      return date
    }

    let plain = ISO8601DateFormatter()
    plain.formatOptions = [.withInternetDateTime]
    if let date = plain.date(from: trimmed) {
      return date
    }

    return nil
  }

  /// 초 또는 밀리초 단위 Unix epoch 값을 날짜로 바꾼다.
  public static func date(fromEpoch value: Double) -> Date {
    guard value.isFinite else { return Date(timeIntervalSince1970: 0) }
    let seconds = value > 1_000_000_000_000 ? value / 1000 : value
    let clamped = min(max(seconds, -62_135_596_800), 253_402_300_799)
    return Date(timeIntervalSince1970: clamped)
  }
}
