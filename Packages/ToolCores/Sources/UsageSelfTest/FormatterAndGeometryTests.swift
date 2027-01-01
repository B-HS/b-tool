import CoreGraphics
import Foundation
import UsageCore

func runFormatterTests() async {
  suite("UsageFormatter")
  let now = Date(timeIntervalSince1970: 1_800_000_000)

  await test("percent") {
    try expectEqual(UsageFormatter.percent(0.426), "43%")
    try expectEqual(UsageFormatter.percent(nil), "—")
    try expectEqual(UsageFormatter.percent(1.0), "100%")
    try expectEqual(UsageFormatter.percent(0), "0%")
    try expectEqual(UsageFormatter.percentPrecise(0.235), "23.5%")
    try expectEqual(UsageFormatter.percentPrecise(0.412), "41.2%")
    try expectEqual(UsageFormatter.percentPrecise(0.0775), "7.75%")
    try expectEqual(UsageFormatter.percentPrecise(0.08), "8%")
    try expectEqual(UsageFormatter.percentPrecise(nil), "—")
    try expectEqual(UsageFormatter.percentPrecise(.infinity), "—")
  }

  await test("resetCountdown") {
    try expectEqual(UsageFormatter.resetCountdown(resetsAt: now.addingTimeInterval(45), now: now), "45초 후")
    try expectEqual(UsageFormatter.resetCountdown(resetsAt: now.addingTimeInterval(30 * 60), now: now), "30분 후")
    try expectEqual(UsageFormatter.resetCountdown(resetsAt: now.addingTimeInterval(2 * 3600 + 3 * 60), now: now), "2시간 3분 후")
    try expectEqual(UsageFormatter.resetCountdown(resetsAt: now.addingTimeInterval(2 * 3600), now: now), "2시간 후")
    try expectEqual(UsageFormatter.resetCountdown(resetsAt: now.addingTimeInterval(25 * 3600), now: now), "1일 1시간 후")
    try expectEqual(UsageFormatter.resetCountdown(resetsAt: now.addingTimeInterval(48 * 3600), now: now), "2일 후")
    try expectEqual(UsageFormatter.resetCountdown(resetsAt: now.addingTimeInterval(-5), now: now), "곧 초기화")
    try expectEqual(UsageFormatter.resetCountdown(resetsAt: nil, now: now), "")
  }

  await test("relativeTime") {
    try expectEqual(UsageFormatter.relativeTime(since: now.addingTimeInterval(-3), now: now), "방금 전")
    try expectEqual(UsageFormatter.relativeTime(since: now.addingTimeInterval(-42), now: now), "42초 전")
    try expectEqual(UsageFormatter.relativeTime(since: now.addingTimeInterval(-300), now: now), "5분 전")
    try expectEqual(UsageFormatter.relativeTime(since: now.addingTimeInterval(-3 * 3600), now: now), "3시간 전")
    try expectEqual(UsageFormatter.relativeTime(since: now.addingTimeInterval(-2 * 86400), now: now), "2일 전")
    try expectEqual(UsageFormatter.relativeTime(since: nil, now: now), "기록 없음")
  }

  await test("countdown") {
    try expectEqual(UsageFormatter.countdown(until: now.addingTimeInterval(42), now: now), "42초 후")
    try expectEqual(UsageFormatter.countdown(until: now.addingTimeInterval(125), now: now), "2분 5초 후")
    try expectEqual(UsageFormatter.countdown(until: now.addingTimeInterval(-1), now: now), "곧 갱신")
    try expectEqual(UsageFormatter.countdown(until: nil, now: now), "—")
  }

  await test("resetDescription 중복 문구 방지") {
    try expectEqual(UsageFormatter.resetDescription(resetsAt: now.addingTimeInterval(2 * 3600), now: now), "2시간 후 초기화")
    try expectEqual(UsageFormatter.resetDescription(resetsAt: now.addingTimeInterval(-10), now: now), "곧 초기화")
    try expectEqual(UsageFormatter.resetDescription(resetsAt: nil, now: now), "")
  }

  await test("비정상 숫자에도 트랩 없이 처리") {
    try expect(UsageFormatter.percent(.infinity) == "—")
    try expect(UsageFormatter.percent(.nan) == "—")
    let hugePercent = UsageFormatter.percent(1e20)
    try expect(hugePercent.hasSuffix("%"))
    let hugeReset = UsageFormatter.resetCountdown(resetsAt: Date(timeIntervalSince1970: 1e20), now: now)
    try expect(!hugeReset.isEmpty)
    let hugeCountdown = UsageFormatter.countdown(until: Date(timeIntervalSince1970: 1e20), now: now)
    try expect(hugeCountdown != "—")
    try expectEqual(UsageFormatter.amount(.infinity), "—")
    try expect(!UsageFormatter.amount(1e20).isEmpty)
    let epoch = FlexibleISO8601.date(fromEpoch: .infinity)
    try expectEqual(epoch.timeIntervalSince1970, 0)
  }

  await test("amount") {
    try expectEqual(UsageFormatter.amount(12), "12")
    try expectEqual(UsageFormatter.amount(12.5), "12.5")
    try expectEqual(UsageFormatter.amount(12, unit: "USD"), "12 USD")
    try expectEqual(UsageFormatter.amount(12.5, unit: nil), "12.5")
  }

  suite("FlexibleISO8601")
  await test("fractional offset와 Z 표기") {
    let withFraction = FlexibleISO8601.date(from: "2026-01-14T07:00:00.248722+00:00")
    try expect(withFraction != nil, "fractional offset parse")
    try expectClose(withFraction!.timeIntervalSince1970, 1768374000.248722, tolerance: 0.001)

    let zulu = FlexibleISO8601.date(from: "2026-11-21T15:00:00.000Z")
    try expect(zulu != nil, "Z fractional parse")

    let plain = FlexibleISO8601.date(from: "2026-09-15T09:30:00Z")
    try expect(plain != nil, "plain parse")

    try expect(FlexibleISO8601.date(from: "not-a-date") == nil)
    try expect(FlexibleISO8601.date(from: "") == nil)
  }

  await test("epoch 초와 밀리초") {
    let seconds = FlexibleISO8601.date(fromEpoch: 1_735_401_600)
    try expectEqual(seconds.timeIntervalSince1970, 1_735_401_600)
    let millis = FlexibleISO8601.date(fromEpoch: 1_792_890_000_000)
    try expectEqual(millis.timeIntervalSince1970, 1_792_890_000)
  }

  suite("FieldCondition과 CredentialValidation")
  let descriptor = ProviderDescriptor(
    id: "fixture",
    displayName: "Fixture",
    summary: "",
    icon: .monogram("F"),
    tint: RGBAColor(hex: 0x123456),
    credentialFields: [
      CredentialFieldSpec(
        id: "mode",
        title: "모드",
        kind: .choice([
          FieldChoice(value: "simple", title: "Simple"),
          FieldChoice(value: "secret", title: "Secret"),
        ]),
        isRequired: true,
        defaultValue: "simple"
      ),
      CredentialFieldSpec(
        id: "token",
        title: "토큰",
        kind: .secret,
        isRequired: true,
        visibleWhen: FieldCondition(fieldID: "mode", allowedValues: ["secret"])
      ),
    ]
  )

  await test("보이지 않는 필수 필드는 검증하지 않는다") {
    let account = ProviderAccount(providerID: "fixture", label: "기본", options: [:])
    try CredentialValidation.validate(account: account, credentials: AccountCredentials(), descriptor: descriptor)
    let visible = ProviderAccount(providerID: "fixture", label: "비밀", options: ["mode": "secret"])
    do {
      try CredentialValidation.validate(account: visible, credentials: AccountCredentials(), descriptor: descriptor)
      throw ExpectationFailure(description: "검증이 실패해야 합니다")
    } catch let error as UsageProviderError {
      guard case .configuration = error else {
        throw ExpectationFailure(description: "configuration 오류가 아닙니다: \(error)")
      }
    }
    let filled = AccountCredentials(["token": "value"])
    try CredentialValidation.validate(account: visible, credentials: filled, descriptor: descriptor)
  }

  await test("descriptor resolvedOption은 기본값을 쓴다") {
    let account = ProviderAccount(providerID: "fixture", label: "기본", options: [:])
    try expectEqual(descriptor.resolvedOption("mode", in: account), "simple")
    let overridden = ProviderAccount(providerID: "fixture", label: "오버라이드", options: ["mode": "secret"])
    try expectEqual(descriptor.resolvedOption("mode", in: overridden), "secret")
  }

  await test("AccountCredentials 설명은 값을 숨긴다") {
    let credentials = AccountCredentials(["apiKey": "super-secret-value"])
    try expect(!credentials.description.contains("super-secret-value"), "description leak")
    try expect(!credentials.debugDescription.contains("super-secret-value"), "debugDescription leak")
    try expect(credentials.description.contains("apiKey"), "key name 표시")
    try expectEqual(credentials.keys, ["apiKey"])
  }

  suite("DockGeometry")
  let mainScreen = ScreenGeometry(
    frameCG: CGRect(x: 0, y: 0, width: 3024, height: 1964),
    visibleFrameCG: CGRect(x: 0, y: 65, width: 3024, height: 1847),
    isPrimary: true
  )
  let prefs = DockPreferences(
    orientation: .bottom,
    autohide: false,
    tilesize: 32,
    magnification: false,
    largesize: 0,
    persistentAppCount: 9
  )

  await test("AX 없이 하단 Dock 추정 배치") {
    let request = DockPlacementRequest(
      screens: [mainScreen],
      dockListRectCG: nil,
      preferences: prefs,
      preferredSide: .auto,
      panelDesiredWidth: 420
    )
    let placement = DockGeometry.place(request)
    try expect(!placement.isHidden)
    try expect(!placement.usesPreciseDockFrame)
    try expectEqual(placement.orientation, .bottom)
    let inset = 1964.0 - 1912.0
    let shelf = inset * 0.88
    try expectClose(Double(placement.dockFrameCG.height), shelf, tolerance: 0.001)
    try expectEqual(placement.panelFrameCG.height, placement.dockFrameCG.height)
    try expectEqual(placement.panelFrameCG.maxY, placement.dockFrameCG.maxY)
    try expectClose(Double(placement.dockFrameCG.minY), 1912.0 + inset * 0.02, tolerance: 0.001, "Dock 선반 상단은 위쪽 여백 2% 아래에서 시작")
    try expectClose(Double(1964.0 - placement.dockFrameCG.maxY), inset * 0.10, tolerance: 0.001, "Dock 하단 부유 간격 10%")
    let onRight = placement.panelFrameCG.minX == placement.dockFrameCG.maxX + 10
    let onLeft = placement.panelFrameCG.maxX == placement.dockFrameCG.minX - 10
    try expect(onRight || onLeft, "패널이 Dock 옆에 붙어야 합니다")
    try expect(placement.panelFrameCG.minX >= 8 && placement.panelFrameCG.maxX <= 3024 - 8)
  }

  await test("왼쪽 선호와 오른쪽 선호") {
    let base = DockPlacementRequest(
      screens: [mainScreen],
      dockListRectCG: nil,
      preferences: prefs,
      preferredSide: .left,
      panelDesiredWidth: 420
    )
    let left = DockGeometry.place(base)
    try expectEqual(left.panelFrameCG.maxX, left.dockFrameCG.minX - 10)
    let right = DockGeometry.place(DockPlacementRequest(
      screens: [mainScreen], dockListRectCG: nil, preferences: prefs, preferredSide: .right, panelDesiredWidth: 420
    ))
    try expectEqual(right.panelFrameCG.minX, right.dockFrameCG.maxX + 10)
  }

  await test("정밀 AX Dock 사각형 배치") {
    let axRect = CGRect(x: 1100, y: 1880, width: 620, height: 74)
    let request = DockPlacementRequest(
      screens: [mainScreen],
      dockListRectCG: axRect,
      preferences: prefs,
      preferredSide: .right,
      panelDesiredWidth: 460
    )
    let placement = DockGeometry.place(request)
    try expect(placement.usesPreciseDockFrame)
    try expect(!placement.isHidden)
    try expectEqual(placement.orientation, .bottom)
    let inset = mainScreen.frameCG.maxY - mainScreen.visibleFrameCG.maxY
    let shelf = inset * 0.88
    try expectClose(Double(placement.dockFrameCG.height), Double(shelf), tolerance: 0.001)
    // AXList y가 실제 캡슐보다 위여도 visibleFrame 기준 시각 Dock에 정렬한다.
    try expectClose(Double(placement.dockFrameCG.minY), Double(mainScreen.frameCG.maxY - inset * 0.10 - shelf), tolerance: 0.001, "Dock 시각 상단 정렬")
    try expectEqual(placement.dockFrameCG.minX, axRect.minX)
    try expectEqual(placement.dockFrameCG.width, axRect.width)
    try expectEqual(placement.panelFrameCG.height, shelf)
    try expectEqual(placement.panelFrameCG.maxY, placement.dockFrameCG.maxY)
    try expectEqual(placement.panelFrameCG.minX, placement.dockFrameCG.maxX + 10)
    try expectEqual(placement.panelFrameCG.width, 460)
  }

  await test("왼쪽 Dock") {
    let screen = ScreenGeometry(
      frameCG: CGRect(x: 0, y: 0, width: 1920, height: 1080),
      visibleFrameCG: CGRect(x: 72, y: 24, width: 1848, height: 1056),
      isPrimary: true
    )
    let leftPrefs = DockPreferences(orientation: .left, autohide: false, tilesize: 40, persistentAppCount: 8)
    let request = DockPlacementRequest(
      screens: [screen], dockListRectCG: nil, preferences: leftPrefs, preferredSide: .auto, panelDesiredWidth: 400
    )
    let placement = DockGeometry.place(request)
    try expect(!placement.isHidden)
    try expectEqual(placement.orientation, .left)
    try expectClose(Double(placement.dockFrameCG.minX), 7.2, tolerance: 0.001)
    try expectClose(Double(placement.dockFrameCG.width), 63.36, tolerance: 0.001)
    try expectEqual(placement.panelFrameCG.minX, placement.dockFrameCG.maxX + 10)
    try expectEqual(placement.panelFrameCG.height, placement.dockFrameCG.width)
    try expectEqual(placement.panelFrameCG.maxY, placement.dockFrameCG.maxY)
    try expectEqual(placement.panelFrameCG.width, 400)
  }

  await test("오른쪽 Dock") {
    let screen = ScreenGeometry(
      frameCG: CGRect(x: 0, y: 0, width: 1920, height: 1080),
      visibleFrameCG: CGRect(x: 0, y: 24, width: 1848, height: 1056),
      isPrimary: true
    )
    let rightPrefs = DockPreferences(orientation: .right, autohide: false, tilesize: 40, persistentAppCount: 8)
    let request = DockPlacementRequest(
      screens: [screen], dockListRectCG: nil, preferences: rightPrefs, preferredSide: .auto, panelDesiredWidth: 400
    )
    let placement = DockGeometry.place(request)
    try expect(!placement.isHidden)
    try expectEqual(placement.orientation, .right)
    try expectClose(Double(placement.dockFrameCG.maxX), 1912.8, tolerance: 0.001)
    try expectClose(Double(placement.dockFrameCG.width), 63.36, tolerance: 0.001)
    try expectEqual(placement.panelFrameCG.maxX, placement.dockFrameCG.minX - 10)
    try expectEqual(placement.panelFrameCG.width, 400)
  }

  await test("visibleFrame 예약이 없는 떠 있는 Dock은 추정 선반 높이와 부유 간격을 쓴다") {
    let screen = ScreenGeometry(
      frameCG: CGRect(x: 0, y: 0, width: 1920, height: 1080),
      visibleFrameCG: CGRect(x: 0, y: 0, width: 1920, height: 1080),
      isPrimary: true
    )
    let floatingPrefs = DockPreferences(orientation: .bottom, autohide: false, tilesize: 32, persistentAppCount: 9)
    let request = DockPlacementRequest(
      screens: [screen], dockListRectCG: nil, preferences: floatingPrefs, preferredSide: .auto, panelDesiredWidth: 420
    )
    let placement = DockGeometry.place(request)
    try expect(!placement.isHidden)
    let shelf = floatingPrefs.estimatedShelfHeight
    try expectEqual(placement.dockFrameCG.height, shelf)
    try expectClose(Double(1080.0 - placement.dockFrameCG.maxY), Double(floatingPrefs.estimatedBottomGap), tolerance: 0.001)
    try expectEqual(placement.panelFrameCG.height, shelf)
    try expectEqual(placement.panelFrameCG.maxY, placement.dockFrameCG.maxY)
  }

  await test("자동 숨김은 AX 없으면 숨긴다") {
    let hiddenPrefs = DockPreferences(orientation: .bottom, autohide: true, tilesize: 48, persistentAppCount: 5)
    let request = DockPlacementRequest(
      screens: [mainScreen], dockListRectCG: nil, preferences: hiddenPrefs, preferredSide: .auto, panelDesiredWidth: 400
    )
    let placement = DockGeometry.place(request)
    try expect(placement.isHidden)
    try expectEqual(placement.panelFrameCG, .zero)
  }

  await test("자동 숨김이어도 유효한 AX 사각형이 있으면 표시한다") {
    let hiddenPrefs = DockPreferences(orientation: .bottom, autohide: true, tilesize: 48, persistentAppCount: 5)
    let axRect = CGRect(x: 1000, y: 1880, width: 1000, height: 70)
    let request = DockPlacementRequest(
      screens: [mainScreen], dockListRectCG: axRect, preferences: hiddenPrefs, preferredSide: .auto, panelDesiredWidth: 400
    )
    let placement = DockGeometry.place(request)
    try expect(!placement.isHidden)
    try expect(placement.usesPreciseDockFrame)
  }

  await test("전체 화면을 덮는 잘못된 AX 사각형은 무시한다") {
    let bogus = CGRect(x: 0, y: 0, width: 3024, height: 1964)
    let request = DockPlacementRequest(
      screens: [mainScreen], dockListRectCG: bogus, preferences: prefs, preferredSide: .auto, panelDesiredWidth: 400
    )
    let placement = DockGeometry.place(request)
    try expect(!placement.usesPreciseDockFrame)
    try expect(!placement.isHidden)
  }

  await test("다중 디스플레이에서 AX 사각형이 있는 화면을 고른다") {
    let primary = ScreenGeometry(
      frameCG: CGRect(x: 0, y: 0, width: 1512, height: 982),
      visibleFrameCG: CGRect(x: 0, y: 65, width: 1512, height: 865),
      isPrimary: true
    )
    let secondary = ScreenGeometry(
      frameCG: CGRect(x: 1512, y: 0, width: 1920, height: 1080),
      visibleFrameCG: CGRect(x: 1512, y: 0, width: 1920, height: 1080),
      isPrimary: false
    )
    let axRect = CGRect(x: 2300, y: 1000, width: 400, height: 64)
    let request = DockPlacementRequest(
      screens: [primary, secondary], dockListRectCG: axRect, preferences: prefs, preferredSide: .left, panelDesiredWidth: 300
    )
    let placement = DockGeometry.place(request)
    try expectEqual(placement.screenIndex, 1)
    try expect(!placement.isHidden)
    try expect(placement.panelFrameCG.maxX <= secondary.frameCG.maxX)
    try expect(placement.panelFrameCG.minX >= secondary.frameCG.minX)
  }

  await test("공간이 부족하면 폭을 줄이고 양쪽 모두 부족하면 숨긴다") {
    let screen = ScreenGeometry(
      frameCG: CGRect(x: 0, y: 0, width: 1200, height: 800),
      visibleFrameCG: CGRect(x: 0, y: 60, width: 1200, height: 700),
      isPrimary: true
    )
    let widePrefs = DockPreferences(orientation: .bottom, autohide: false, tilesize: 32, persistentAppCount: 30)
    let axRect = CGRect(x: 200, y: 720, width: 800, height: 60)
    let request = DockPlacementRequest(
      screens: [screen], dockListRectCG: axRect, preferences: widePrefs, preferredSide: .right, panelDesiredWidth: 300
    )
    let placement = DockGeometry.place(request)
    try expect(!placement.isHidden)
    try expect(placement.panelFrameCG.width <= 182.01, "남은 공간으로 줄어야 합니다")

    let tightAX = CGRect(x: 20, y: 720, width: 1160, height: 60)
    let hiddenRequest = DockPlacementRequest(
      screens: [screen], dockListRectCG: tightAX, preferences: widePrefs, preferredSide: .right, panelDesiredWidth: 300
    )
    let hidden = DockGeometry.place(hiddenRequest)
    try expect(hidden.isHidden)
  }

  await test("panelHeightOverride는 Dock 크기 안에서 상단을 고정하고 아래로 조절한다") {
    let base = DockPlacementRequest(
      screens: [mainScreen],
      dockListRectCG: nil,
      preferences: prefs,
      preferredSide: .right,
      panelDesiredWidth: 420
    )
    let auto = DockGeometry.place(base)
    let autoHeight: CGFloat = 52 * 0.88
    let wider = DockGeometry.place(DockPlacementRequest(
      screens: [mainScreen],
      dockListRectCG: nil,
      preferences: prefs,
      preferredSide: .right,
      panelDesiredWidth: 420,
      panelHeightOverride: 30
    ))
    try expectEqual(wider.panelFrameCG.height, 30)
    try expectEqual(wider.panelFrameCG.minY, auto.panelFrameCG.minY)
    try expectEqual(wider.panelFrameCG.maxY, auto.panelFrameCG.minY + 30)
    try expectEqual(wider.panelFrameCG.minX, auto.panelFrameCG.minX)

    let tooTall = DockGeometry.place(DockPlacementRequest(
      screens: [mainScreen],
      dockListRectCG: nil,
      preferences: prefs,
      preferredSide: .right,
      panelDesiredWidth: 420,
      panelHeightOverride: 200
    ))
    try expectEqual(tooTall.panelFrameCG.height, autoHeight)
    try expectEqual(tooTall.panelFrameCG.minY, auto.panelFrameCG.minY)
    try expectEqual(tooTall.panelFrameCG.maxY, auto.panelFrameCG.maxY)

    let shorter = DockGeometry.place(DockPlacementRequest(
      screens: [mainScreen],
      dockListRectCG: nil,
      preferences: prefs,
      preferredSide: .right,
      panelDesiredWidth: 420,
      panelHeightOverride: 10
    ))
    try expectEqual(shorter.panelFrameCG.height, 24)
    try expectEqual(shorter.panelFrameCG.minY, auto.panelFrameCG.minY)
    try expectEqual(shorter.panelFrameCG.maxY, auto.panelFrameCG.minY + 24)
  }

  await test("panelHorizontalOffset는 좌우로 이동하고 Dock 구간에서는 반대쪽으로 스냅한다") {
    let base = DockPlacementRequest(
      screens: [mainScreen],
      dockListRectCG: nil,
      preferences: prefs,
      preferredSide: .right,
      panelDesiredWidth: 420
    )
    let auto = DockGeometry.place(base)
    try expectEqual(auto.panelFrameCG.minX, auto.dockFrameCG.maxX + 10)

    let movedRight = DockGeometry.place(DockPlacementRequest(
      screens: [mainScreen],
      dockListRectCG: nil,
      preferences: prefs,
      preferredSide: .right,
      panelDesiredWidth: 420,
      panelHorizontalOffset: 100
    ))
    try expectEqual(movedRight.panelFrameCG.minX, auto.panelFrameCG.minX + 100)

    let snappedLeft = DockGeometry.place(DockPlacementRequest(
      screens: [mainScreen],
      dockListRectCG: nil,
      preferences: prefs,
      preferredSide: .right,
      panelDesiredWidth: 420,
      panelHorizontalOffset: -600
    ))
    try expectEqual(snappedLeft.panelFrameCG.maxX, snappedLeft.dockFrameCG.minX - 10)

    let movedLeft = DockGeometry.place(DockPlacementRequest(
      screens: [mainScreen],
      dockListRectCG: nil,
      preferences: prefs,
      preferredSide: .right,
      panelDesiredWidth: 420,
      panelHorizontalOffset: -1000
    ))
    try expectEqual(movedLeft.panelFrameCG.minX, auto.panelFrameCG.minX - 1000)

    let clampedRight = DockGeometry.place(DockPlacementRequest(
      screens: [mainScreen],
      dockListRectCG: nil,
      preferences: prefs,
      preferredSide: .right,
      panelDesiredWidth: 420,
      panelHorizontalOffset: 99999
    ))
    try expectEqual(clampedRight.panelFrameCG.maxX, 3024 - 8)
  }

  await test("DockPreferences 추정 길이") {
    let small = DockPreferences(tilesize: 32, persistentAppCount: 4, persistentOtherCount: 0, recentAppCount: 0).estimatedLength
    let large = DockPreferences(tilesize: 32, persistentAppCount: 12, persistentOtherCount: 2, recentAppCount: 3).estimatedLength
    try expect(large > small)
    try expect(small > 32 * 4)
    try expectClose(Double(DockGeometry.panelCornerRadius(forHeight: 44)), 14.08, tolerance: 0.001)
    try expectClose(Double(DockGeometry.panelCornerRadius(forHeight: 30)), 9.6, tolerance: 0.001)
    try expectClose(Double(DockPreferences(tilesize: 32).estimatedShelfHeight), 46.4, tolerance: 0.001)
    try expectClose(Double(DockPreferences(tilesize: 78).estimatedShelfHeight), 101.6, tolerance: 0.001)
    try expectEqual(DockPreferences().estimatedBottomGap, 5)
  }
}
