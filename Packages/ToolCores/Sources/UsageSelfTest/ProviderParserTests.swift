import Foundation
import UsageCore
import UsageProviders

func runProviderParserTests() async {
  suite("CodexUsageParser")

  await test("wham usage 응답 파싱") {
    let object: [String: Any] = [
      "plan_type": "pro",
      "rate_limit": [
        "primary_window": ["used_percent": 15, "reset_at": 1_735_401_600, "limit_window_seconds": 18_000],
        "secondary_window": ["used_percent": 5, "reset_at": 1_735_920_000, "limit_window_seconds": 604_800],
      ],
      "credits": ["has_credits": true, "unlimited": false, "balance": "9.99"],
    ]
    let parsed = try CodexUsageParser.parse(data: jsonData(object))
    try expectEqual(parsed.planName, "pro")
    try expectEqual(parsed.metrics.count, 3)
    let primary = parsed.metrics[0]
    try expectEqual(primary.title, "세션 (5시간)")
    try expect(primary.isPrimary)
    try expectClose(primary.usedFraction ?? -1, 0.15)
    try expectEqual(primary.resetsAt?.timeIntervalSince1970, 1_735_401_600)
    try expectEqual(parsed.metrics[1].title, "주간")
    try expectClose(parsed.metrics[1].usedFraction ?? -1, 0.05)
    try expect(!parsed.metrics[1].isPrimary)
    let credits = parsed.metrics[2]
    try expectEqual(credits.id, "credits")
    try expectEqual(credits.detail ?? "", "$9.99 남음")
    try expect(credits.usedFraction == nil)
  }

  await test("숫자 balance와 30일 창, additional_rate_limits") {
    let object: [String: Any] = [
      "plan_type": "plus",
      "rate_limit": [
        "primary_window": ["used_percent": "20", "reset_at": 1_735_401_600, "limit_window_seconds": 2_592_000],
      ],
      "credits": ["has_credits": true, "unlimited": false, "balance": 9.5],
      "additional_rate_limits": [
        [
          "limit_name": "GPT-5",
          "rate_limit": [
            "primary_window": ["used_percent": 33, "reset_at": 1_735_401_600, "limit_window_seconds": 18_000],
          ],
        ],
      ],
    ]
    let parsed = try CodexUsageParser.parse(data: jsonData(object))
    try expectEqual(parsed.metrics[0].title, "월간")
    try expectClose(parsed.metrics[0].usedFraction ?? -1, 0.2)
    try expectEqual(parsed.metrics[1].title, "GPT-5 · 세션 (5시간)")
    try expectEqual(parsed.metrics[2].detail ?? "", "$9.5 남음")
  }

  await test("credits unlimited") {
    let object: [String: Any] = [
      "plan_type": "team",
      "rate_limit": [
        "primary_window": ["used_percent": 0, "reset_at": 1_735_401_600, "limit_window_seconds": 10_800],
      ],
      "credits": ["has_credits": true, "unlimited": true],
    ]
    let parsed = try CodexUsageParser.parse(data: jsonData(object))
    try expectEqual(parsed.metrics[0].title, "3시간")
    try expectEqual(parsed.metrics[1].detail ?? "", "무제한")
  }

  await test("비정상적으로 큰 창 길이와 퍼센트도 트랩 없이 파싱한다") {
    let object: [String: Any] = [
      "plan_type": "pro",
      "rate_limit": [
        "primary_window": ["used_percent": 1e20, "reset_at": 1e20, "limit_window_seconds": 1e20],
        "secondary_window": ["used_percent": 5, "reset_at": 1_735_920_000, "limit_window_seconds": "inf"],
      ],
    ]
    let parsed = try CodexUsageParser.parse(data: jsonData(object))
    try expectEqual(parsed.metrics.count, 2)
    try expect(!parsed.metrics[0].title.isEmpty)
    try expectEqual(parsed.metrics[1].title, "한도")
  }

  await test("형식이 다르면 decoding 오류") {
    do {
      _ = try CodexUsageParser.parse(data: Data("{\"rate_limit\": 5}".utf8))
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .decoding = error else { throw ExpectationFailure(description: "decoding 오류가 아닙니다: \(error)") }
    }
  }

  suite("OllamaBalanceParser")

  await test("크레딧 플랜 파싱") {
    let data = jsonData([
      "included": [
        "balance_usd": 72.5,
        "allowance_usd": 100,
        "period": ["from": "2026-09-15T09:30:00Z", "until": "2026-10-15T09:30:00Z"],
      ],
      "purchased": ["balance_usd": 25],
    ])
    let metrics = try OllamaBalanceParser.parse(data: data)
    try expectEqual(metrics.count, 2)
    try expectEqual(metrics[0].id, "monthly-credits")
    try expect(metrics[0].isPrimary)
    try expectClose(metrics[0].usedFraction ?? -1, 0.275)
    try expectEqual(metrics[0].detail ?? "", "잔액 $72.50 / $100.00")
    try expectEqual(metrics[0].resetsAt?.timeIntervalSince1970, 1_792_056_600)
    try expectEqual(metrics[0].window ?? 0, 30 * 86400)
    try expectEqual(metrics[1].id, "purchased-credits")
    try expectEqual(metrics[1].detail ?? "", "잔액 $25.00")
  }

  await test("레거시 세션·주간 한도 파싱") {
    let data = jsonData([
      "included": [
        "session": ["remaining_percent": 75, "resets_at": "2026-10-01T07:00:00Z"],
        "weekly": ["remaining_percent": 40, "resets_at": "2026-10-05T00:00:00Z"],
      ],
      "purchased": ["balance_usd": 0],
    ])
    let metrics = try OllamaBalanceParser.parse(data: data)
    try expectEqual(metrics.count, 3)
    try expectEqual(metrics[0].id, "session")
    try expect(metrics[0].isPrimary)
    try expectClose(metrics[0].usedFraction ?? -1, 0.25)
    try expectEqual(metrics[1].id, "weekly")
    try expectClose(metrics[1].usedFraction ?? -1, 0.6)
    try expectEqual(metrics[2].id, "purchased-credits")
  }

  await test("allowance가 0이면 퍼센트를 합성하지 않는다") {
    let data = jsonData([
      "included": ["balance_usd": 5, "allowance_usd": 0, "period": ["until": "2026-10-15T09:30:00Z"]],
    ])
    let metrics = try OllamaBalanceParser.parse(data: data)
    try expectEqual(metrics.count, 1)
    try expect(metrics[0].usedFraction == nil)
    try expectEqual(metrics[0].detail ?? "", "잔액 $5.00")
  }

  await test("알 수 없는 형식은 decoding 오류") {
    do {
      _ = try OllamaBalanceParser.parse(data: jsonData(["included": ["foo": 1]]))
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .decoding = error else { throw ExpectationFailure(description: "decoding 오류가 아닙니다: \(error)") }
    }
  }

  suite("OpenCodeGoUsageParser")

  await test("rolling/weekly/monthly 파싱") {
    let data = jsonData([
      "usage": [
        "rolling": ["status": "ok", "percent": 30, "resetsAt": "2026-11-21T15:00:00.000Z"],
        "weekly": ["status": "rate-limited", "percent": 100, "resetsAt": "2026-11-23T00:00:00.000Z"],
        "monthly": ["status": "ok", "percent": 50.5, "resetsAt": "2026-12-01T00:00:00.000Z"],
      ],
    ])
    let metrics = try OpenCodeGoUsageParser.parse(data: data)
    try expectEqual(metrics.count, 3)
    try expectEqual(metrics[0].id, "rolling")
    try expectEqual(metrics[0].title, "롤링 (5시간)")
    try expect(metrics[0].isPrimary)
    try expectClose(metrics[0].usedFraction ?? -1, 0.3)
    try expect(metrics[0].resetsAt != nil)
    try expectEqual(metrics[1].id, "weekly")
    try expectClose(metrics[1].usedFraction ?? -1, 1.0)
    try expectEqual(metrics[1].detail ?? "", "한도 도달")
    try expectClose(metrics[2].usedFraction ?? -1, 0.505)
  }

  await test("usage 창이 없으면 decoding 오류") {
    do {
      _ = try OpenCodeGoUsageParser.parse(data: Data("{\"usage\":{}}".utf8))
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .decoding = error else { throw ExpectationFailure(description: "decoding 오류가 아닙니다: \(error)") }
    }
  }
}
