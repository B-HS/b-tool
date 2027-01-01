import CoreGraphics
import Foundation

public enum DockOrientation: String, Sendable, Codable, CaseIterable {
  case bottom
  case left
  case right
}

public enum PanelSide: String, Sendable, Codable, CaseIterable {
  case auto
  case left
  case right
}

public struct ScreenGeometry: Equatable, Sendable {
  public var frameCG: CGRect
  public var visibleFrameCG: CGRect
  public var isPrimary: Bool

  public init(frameCG: CGRect, visibleFrameCG: CGRect, isPrimary: Bool) {
    self.frameCG = frameCG
    self.visibleFrameCG = visibleFrameCG
    self.isPrimary = isPrimary
  }
}

public struct DockPreferences: Equatable, Sendable {
  public var orientation: DockOrientation
  public var autohide: Bool
  public var tilesize: CGFloat
  public var magnification: Bool
  public var largesize: CGFloat
  public var persistentAppCount: Int
  public var persistentOtherCount: Int
  public var recentAppCount: Int

  public init(
    orientation: DockOrientation = .bottom,
    autohide: Bool = false,
    tilesize: CGFloat = 48,
    magnification: Bool = false,
    largesize: CGFloat = 64,
    persistentAppCount: Int = 0,
    persistentOtherCount: Int = 0,
    recentAppCount: Int = 0
  ) {
    self.orientation = orientation
    self.autohide = autohide
    self.tilesize = tilesize
    self.magnification = magnification
    self.largesize = largesize
    self.persistentAppCount = persistentAppCount
    self.persistentOtherCount = persistentOtherCount
    self.recentAppCount = recentAppCount
  }

  /// Accessibility 권한이 없을 때만 쓰는 Dock 막대 길이 근사값. 보수적으로 여유를 더한다.
  public var estimatedLength: CGFloat {
    let iconCount = max(1, persistentAppCount + persistentOtherCount + recentAppCount + 1)
    let base = tilesize * CGFloat(iconCount) + 34
    let magnified = magnification && largesize > tilesize
      ? (largesize - tilesize) * CGFloat(iconCount) * 0.5
      : 0
    return (base + magnified) * 1.12 + 36
  }

  /// visibleFrame 예약 영역을 쓸 수 없을 때(떠 있는 Dock) 쓰는 시각 선반 높이 근사값.
  /// 실측(tilesize 30 → 선반 44pt)에 맞춰 타일의 1.2배 + 상하 패딩 8pt로 계산한다.
  public var estimatedShelfHeight: CGFloat {
    max(32, tilesize * 1.2) + 8
  }

  /// Dock 선반과 화면 가장자리 사이의 부유 간격 기본값.
  public var estimatedBottomGap: CGFloat {
    5
  }
}

public struct DockPlacementRequest: Equatable, Sendable {
  public var screens: [ScreenGeometry]
  public var dockListRectCG: CGRect?
  public var preferences: DockPreferences
  public var preferredSide: PanelSide
  public var panelDesiredWidth: CGFloat
  public var minimumPanelWidth: CGFloat
  public var gap: CGFloat
  public var dockVisualPadding: CGFloat
  public var edgeMargin: CGFloat
  public var panelHeightOverride: CGFloat?
  public var panelHorizontalOffset: CGFloat

  public init(
    screens: [ScreenGeometry],
    dockListRectCG: CGRect?,
    preferences: DockPreferences,
    preferredSide: PanelSide,
    panelDesiredWidth: CGFloat,
    minimumPanelWidth: CGFloat = 120,
    gap: CGFloat = 10,
    dockVisualPadding: CGFloat = 0,
    edgeMargin: CGFloat = 8,
    panelHeightOverride: CGFloat? = nil,
    panelHorizontalOffset: CGFloat = 0
  ) {
    self.screens = screens
    self.dockListRectCG = dockListRectCG
    self.preferences = preferences
    self.preferredSide = preferredSide
    self.panelDesiredWidth = panelDesiredWidth
    self.minimumPanelWidth = minimumPanelWidth
    self.gap = gap
    self.dockVisualPadding = dockVisualPadding
    self.edgeMargin = edgeMargin
    self.panelHeightOverride = panelHeightOverride
    self.panelHorizontalOffset = panelHorizontalOffset
  }
}

public struct DockPlacement: Equatable, Sendable {
  public var panelFrameCG: CGRect
  public var dockFrameCG: CGRect
  public var screenIndex: Int
  public var orientation: DockOrientation
  public var usesPreciseDockFrame: Bool
  public var isHidden: Bool

  public init(
    panelFrameCG: CGRect,
    dockFrameCG: CGRect,
    screenIndex: Int,
    orientation: DockOrientation,
    usesPreciseDockFrame: Bool,
    isHidden: Bool
  ) {
    self.panelFrameCG = panelFrameCG
    self.dockFrameCG = dockFrameCG
    self.screenIndex = screenIndex
    self.orientation = orientation
    self.usesPreciseDockFrame = usesPreciseDockFrame
    self.isHidden = isHidden
  }
}

public enum DockGeometry {
  public static func place(_ request: DockPlacementRequest) -> DockPlacement {
    let screens = request.screens
    guard !screens.isEmpty else {
      return DockPlacement(
        panelFrameCG: .zero,
        dockFrameCG: .zero,
        screenIndex: 0,
        orientation: request.preferences.orientation,
        usesPreciseDockFrame: false,
        isHidden: true
      )
    }

    let precise: (index: Int, rect: CGRect, orientation: DockOrientation)?
    if let raw = request.dockListRectCG,
       let index = screenIndex(containing: raw, screens: screens),
       isUsableDockRect(raw, in: screens[index].frameCG) {
      let orientation = closestEdge(for: raw, in: screens[index].frameCG, fallback: request.preferences.orientation)
      let visual = visualDockRect(
        from: raw,
        orientation: orientation,
        screen: screens[index],
        request: request
      )
      precise = (index, visual, orientation)
    } else {
      precise = nil
    }

    if let precise {
      let screen = screens[precise.index]
      return layout(
        request: request,
        screenIndex: precise.index,
        screen: screen,
        dockRect: precise.rect,
        orientation: precise.orientation,
        usesPrecise: true
      )
    }

    guard let fallback = fallbackDockRect(screens: screens, preferences: request.preferences) else {
      return DockPlacement(
        panelFrameCG: .zero,
        dockFrameCG: .zero,
        screenIndex: primaryIndex(screens),
        orientation: request.preferences.orientation,
        usesPreciseDockFrame: false,
        isHidden: true
      )
    }

    if request.preferences.autohide {
      return DockPlacement(
        panelFrameCG: .zero,
        dockFrameCG: fallback.rect,
        screenIndex: fallback.index,
        orientation: fallback.orientation,
        usesPreciseDockFrame: false,
        isHidden: true
      )
    }

    return layout(
      request: request,
      screenIndex: fallback.index,
      screen: screens[fallback.index],
      dockRect: fallback.rect,
      orientation: fallback.orientation,
      usesPrecise: false
    )
  }

  /// AX 목록 사각형에서 Dock 캡슐(선반)의 시각 사각형을 만든다.
  /// 축 방향(하단 Dock이면 가로) 길이는 AX를 따르고, 두께와 수직 정렬은 visibleFrame 예약 inset에서
  /// 계산한 실제 Dock 시각 사각형을 쓴다. macOS 27의 AXList y는 실제 캡슐보다 5pt 위라
  /// AX 중심 정렬을 쓰면 패널이 Dock보다 위로 떠 보인다.
  private static func visualDockRect(
    from raw: CGRect,
    orientation: DockOrientation,
    screen: ScreenGeometry,
    request: DockPlacementRequest
  ) -> CGRect {
    let padding = request.dockVisualPadding
    let inset = insetFor(screen, orientation: orientation)
    let shelf = max(24, visualShelfHeight(inset: inset, preferences: request.preferences))
    let gap = resolvedGap(inset: inset, shelf: shelf, preferences: request.preferences)
    let bounds = screen.frameCG
    switch orientation {
    case .bottom:
      let height = min(shelf, bounds.height * 0.25)
      return CGRect(
        x: raw.minX - padding,
        y: bounds.maxY - gap - height,
        width: raw.width + padding * 2,
        height: height
      )
    case .left, .right:
      let width = min(shelf, bounds.width * 0.25)
      let x = orientation == .left ? bounds.minX + gap : bounds.maxX - gap - width
      return CGRect(
        x: x,
        y: raw.minY - padding,
        width: width,
        height: raw.height + padding * 2
      )
    }
  }

  /// macOS 26+ 화면 캡처 실측(예약 inset 50pt → Dock 캡슐 44pt, 하단 간격 5pt, 위쪽 여백 1pt)에 맞춰
  /// 예약 영역을 선반 88% + 부유 간격 10% + 위쪽 여백 2%로 나눈다.
  /// 예약 영역이 없으면 타일 크기 기반 근사값을 쓴다.
  private static func visualShelfHeight(inset: CGFloat, preferences: DockPreferences) -> CGFloat {
    if inset >= 32 {
      return inset * dockShelfRatio
    }
    return preferences.estimatedShelfHeight
  }

  private static let dockShelfRatio: CGFloat = 0.88
  private static let dockBottomGapRatio: CGFloat = 0.10

  /// macOS 26+ Dock 캡슐 모서리 곡률 비율. 화면 캡처 실측(선반 44pt → radius 14pt) 기준이다.
  /// 패널 배경을 같은 비율의 `RoundedRectangle(style: .continuous)`로 그려 Dock과 곡률을 맞춘다.
  public static let dockCornerRadiusRatio: CGFloat = 0.32

  public static func panelCornerRadius(forHeight height: CGFloat) -> CGFloat {
    guard height.isFinite, height > 0 else { return 0 }
    return height * dockCornerRadiusRatio
  }

  private static func layout(
    request: DockPlacementRequest,
    screenIndex: Int,
    screen: ScreenGeometry,
    dockRect: CGRect,
    orientation: DockOrientation,
    usesPrecise: Bool
  ) -> DockPlacement {
    let bounds = screen.frameCG
    let margin = request.edgeMargin
    let gap = request.gap
    let desiredWidth = max(1, request.panelDesiredWidth)
    let minimumWidth = min(request.minimumPanelWidth, desiredWidth)
    let autoHeight: CGFloat
    switch orientation {
    case .bottom:
      autoHeight = dockRect.height
    case .left, .right:
      autoHeight = dockRect.width
    }
    let maxHeight: CGFloat
    switch orientation {
    case .bottom:
      maxHeight = max(24, bounds.maxY - max(dockRect.minY, bounds.minY))
    case .left, .right:
      maxHeight = max(24, bounds.height)
    }
    // Sync(자동) 높이는 Dock 선반 두께와 같고, 수동 높이는 그 범위 안에서만 늘리고 줄인다.
    let heightLimit = min(autoHeight, maxHeight)
    let height: CGFloat
    if let override = request.panelHeightOverride, override.isFinite {
      height = min(max(override, 24), max(24, heightLimit))
    } else {
      height = heightLimit
    }
    // 하단 Dock에서는 패널 상단을 Dock 상단에 고정해 높이를 키우면 아래로 확장되게 한다.
    let bottomAlignedY = min(max(dockRect.maxY - height, bounds.minY), max(bounds.minY, bounds.maxY - height))
    let topAlignedY = min(max(dockRect.minY, bounds.minY), max(bounds.minY, bounds.maxY - height))
    let anchorY: CGFloat
    switch orientation {
    case .bottom:
      anchorY = topAlignedY
    case .left, .right:
      anchorY = bottomAlignedY
    }

    var panelRect = CGRect.zero
    var available: CGFloat = 0

    switch orientation {
    case .bottom:
      let leftSpace = dockRect.minX - gap - (bounds.minX + margin)
      let rightSpace = (bounds.maxX - margin) - (dockRect.maxX + gap)
      let useLeft: Bool
      switch request.preferredSide {
      case .auto:
        useLeft = leftSpace > rightSpace
      case .left:
        useLeft = leftSpace >= minimumWidth || leftSpace >= rightSpace
      case .right:
        useLeft = !(rightSpace >= minimumWidth || rightSpace >= leftSpace)
      }
      available = useLeft ? leftSpace : rightSpace
      if available < minimumWidth {
        let other = useLeft ? rightSpace : leftSpace
        if other >= minimumWidth {
          available = other
          return finishPanel(
            useLeft: !useLeft,
            available: available,
            desiredWidth: desiredWidth,
            bounds: bounds,
            dockRect: dockRect,
            gap: gap,
            height: height,
            bottomY: anchorY,
            orientation: orientation,
            screenIndex: screenIndex,
            usesPrecise: usesPrecise,
            edgeMargin: margin,
            horizontalOffset: request.panelHorizontalOffset
          )
        }
        return DockPlacement(
          panelFrameCG: .zero,
          dockFrameCG: dockRect,
          screenIndex: screenIndex,
          orientation: orientation,
          usesPreciseDockFrame: usesPrecise,
          isHidden: true
        )
      }
      return finishPanel(
        useLeft: useLeft,
        available: available,
        desiredWidth: desiredWidth,
        bounds: bounds,
        dockRect: dockRect,
        gap: gap,
        height: height,
        bottomY: anchorY,
        orientation: orientation,
        screenIndex: screenIndex,
        usesPrecise: usesPrecise,
        edgeMargin: margin,
        horizontalOffset: request.panelHorizontalOffset
      )

    case .left:
      let x = dockRect.maxX + gap
      available = bounds.maxX - margin - x
      guard available >= minimumWidth else {
        return hiddenPlacement(screenIndex: screenIndex, dockRect: dockRect, orientation: orientation, usesPrecise: usesPrecise)
      }
      let width = min(desiredWidth, available)
      let offsetY = min(max(anchorY + request.panelHorizontalOffset, bounds.minY), max(bounds.minY, bounds.maxY - height))
      panelRect = CGRect(x: x, y: offsetY, width: width, height: height)

    case .right:
      let rightEdge = dockRect.minX - gap
      available = rightEdge - (bounds.minX + margin)
      guard available >= minimumWidth else {
        return hiddenPlacement(screenIndex: screenIndex, dockRect: dockRect, orientation: orientation, usesPrecise: usesPrecise)
      }
      let width = min(desiredWidth, available)
      let offsetY = min(max(anchorY + request.panelHorizontalOffset, bounds.minY), max(bounds.minY, bounds.maxY - height))
      panelRect = CGRect(x: rightEdge - width, y: offsetY, width: width, height: height)
    }

    panelRect.origin.x = min(max(panelRect.minX, bounds.minX + margin), max(bounds.minX + margin, bounds.maxX - margin - panelRect.width))
    panelRect.origin.y = min(max(panelRect.minY, bounds.minY), max(bounds.minY, bounds.maxY - panelRect.height))

    return DockPlacement(
      panelFrameCG: panelRect,
      dockFrameCG: dockRect,
      screenIndex: screenIndex,
      orientation: orientation,
      usesPreciseDockFrame: usesPrecise,
      isHidden: false
    )
  }

  private static func finishPanel(
    useLeft: Bool,
    available: CGFloat,
    desiredWidth: CGFloat,
    bounds: CGRect,
    dockRect: CGRect,
    gap: CGFloat,
    height: CGFloat,
    bottomY: CGFloat,
    orientation: DockOrientation,
    screenIndex: Int,
    usesPrecise: Bool,
    edgeMargin: CGFloat,
    horizontalOffset: CGFloat
  ) -> DockPlacement {
    let width = min(desiredWidth, available)
    let baseX = useLeft ? dockRect.minX - gap - width : dockRect.maxX + gap
    let candidate = baseX + horizontalOffset
    let minX = bounds.minX + edgeMargin
    let maxX = max(minX, bounds.maxX - edgeMargin - width)

    // Dock과 겹치는 구간은 왼쪽/오른쪽 슬롯 중 가까운 쪽으로 스냅한다.
    let leftMax = dockRect.minX - gap - width
    let rightMin = dockRect.maxX + gap
    let leftInterval: ClosedRange<CGFloat>? = leftMax >= minX ? (minX...min(leftMax, maxX)) : nil
    let rightInterval: ClosedRange<CGFloat>? = rightMin <= maxX ? (max(rightMin, minX)...maxX) : nil

    func clamped(_ value: CGFloat, to range: ClosedRange<CGFloat>) -> CGFloat {
      min(max(value, range.lowerBound), range.upperBound)
    }

    let x: CGFloat
    if let left = leftInterval, left.contains(candidate) {
      x = candidate
    } else if let right = rightInterval, right.contains(candidate) {
      x = candidate
    } else if let left = leftInterval, let right = rightInterval {
      let leftDistance = min(abs(candidate - left.lowerBound), abs(candidate - left.upperBound))
      let rightDistance = min(abs(candidate - right.lowerBound), abs(candidate - right.upperBound))
      x = leftDistance <= rightDistance ? clamped(candidate, to: left) : clamped(candidate, to: right)
    } else if let left = leftInterval {
      x = clamped(candidate, to: left)
    } else if let right = rightInterval {
      x = clamped(candidate, to: right)
    } else {
      x = min(max(candidate, minX), maxX)
    }
    let panelRect = CGRect(x: x, y: bottomY, width: width, height: height)
    return DockPlacement(
      panelFrameCG: panelRect,
      dockFrameCG: dockRect,
      screenIndex: screenIndex,
      orientation: orientation,
      usesPreciseDockFrame: usesPrecise,
      isHidden: false
    )
  }

  private static func hiddenPlacement(
    screenIndex: Int,
    dockRect: CGRect,
    orientation: DockOrientation,
    usesPrecise: Bool
  ) -> DockPlacement {
    DockPlacement(
      panelFrameCG: .zero,
      dockFrameCG: dockRect,
      screenIndex: screenIndex,
      orientation: orientation,
      usesPreciseDockFrame: usesPrecise,
      isHidden: true
    )
  }

  public static func primaryIndex(_ screens: [ScreenGeometry]) -> Int {
    screens.firstIndex(where: \.isPrimary) ?? 0
  }

  public static func screenIndex(containing rect: CGRect, screens: [ScreenGeometry]) -> Int? {
    var best: (index: Int, area: CGFloat)?
    for (index, screen) in screens.enumerated() {
      let intersection = rect.intersection(screen.frameCG)
      guard !intersection.isNull, !intersection.isEmpty else { continue }
      let area = intersection.width * intersection.height
      if best == nil || area > best!.area {
        best = (index, area)
      }
    }
    guard let best, best.area > 0 else { return nil }
    let rectArea = max(1, rect.width * rect.height)
    guard best.area / rectArea >= 0.2 else { return nil }
    return best.index
  }

  private static func isUsableDockRect(_ rect: CGRect, in screen: CGRect) -> Bool {
    guard !rect.isNull, !rect.isEmpty, rect.width.isFinite, rect.height.isFinite else { return false }
    guard min(rect.width, rect.height) >= 20 else { return false }
    guard rect.width < screen.width * 0.9 || rect.height < screen.height * 0.9 else { return false }
    let intersection = rect.intersection(screen)
    guard !intersection.isNull, !intersection.isEmpty else { return false }
    let rectArea = rect.width * rect.height
    let overlap = intersection.width * intersection.height
    return overlap / max(1, rectArea) >= 0.5
  }

  public static func closestEdge(for rect: CGRect, in screen: CGRect, fallback: DockOrientation) -> DockOrientation {
    // 가로로 긴 목록은 하단 Dock, 세로로 긴 목록은 좌/우 Dock으로 판별한다.
    if rect.width >= rect.height * 1.5 {
      return .bottom
    }
    if rect.height >= rect.width * 1.5 {
      let toLeft = abs(rect.minX - screen.minX)
      let toRight = abs(screen.maxX - rect.maxX)
      return toLeft <= toRight ? .left : .right
    }
    let toBottom = abs(screen.maxY - rect.maxY)
    let toLeft = abs(rect.minX - screen.minX)
    let toRight = abs(screen.maxX - rect.maxX)
    if toBottom <= toLeft && toBottom <= toRight { return .bottom }
    if toLeft <= toRight { return .left }
    return .right
  }

  public static func fallbackDockRect(
    screens: [ScreenGeometry],
    preferences: DockPreferences
  ) -> (index: Int, rect: CGRect, orientation: DockOrientation)? {
    let orientation = preferences.orientation
    let candidates = screens.enumerated().compactMap { index, screen -> (Int, ScreenGeometry, CGFloat)? in
      let inset = insetFor(screen, orientation: orientation)
      return inset > 1 ? (index, screen, inset) : nil
    }
    let chosen: (index: Int, screen: ScreenGeometry, inset: CGFloat)
    if let best = candidates.max(by: { $0.2 < $1.2 }) {
      chosen = best
    } else {
      let primary = primaryIndex(screens)
      chosen = (primary, screens[primary], 0)
    }
    let screen = chosen.screen.frameCG
    let margin = 8.0
    switch orientation {
    case .bottom:
      let shelf = min(max(visualShelfHeight(inset: chosen.inset, preferences: preferences), 24), screen.height * 0.25)
      let gap = resolvedGap(inset: chosen.inset, shelf: shelf, preferences: preferences)
      let length = min(preferences.estimatedLength, screen.width - margin * 2)
      let rect = CGRect(
        x: screen.midX - length / 2,
        y: screen.maxY - gap - shelf,
        width: length,
        height: shelf
      )
      return (chosen.index, rect, orientation)
    case .left, .right:
      let shelf = min(max(visualShelfHeight(inset: chosen.inset, preferences: preferences), 24), screen.width * 0.25)
      let gap = resolvedGap(inset: chosen.inset, shelf: shelf, preferences: preferences)
      let length = min(preferences.estimatedLength, screen.height - margin * 2)
      let rect = CGRect(
        x: orientation == .left ? screen.minX + gap : screen.maxX - gap - shelf,
        y: screen.midY - length / 2,
        width: shelf,
        height: length
      )
      return (chosen.index, rect, orientation)
    }
  }

  /// visibleFrame 예약 영역에서 부유 간격(10%)을 계산한다. 나머지 2%는 콘텐츠 경계 쪽 여백이다.
  private static func resolvedGap(inset: CGFloat, shelf: CGFloat, preferences: DockPreferences) -> CGFloat {
    guard inset >= 32 else {
      return preferences.estimatedBottomGap
    }
    return min(max(inset * dockBottomGapRatio, 0), 28)
  }

  private static func insetFor(_ screen: ScreenGeometry, orientation: DockOrientation) -> CGFloat {
    switch orientation {
    case .bottom:
      return screen.frameCG.maxY - screen.visibleFrameCG.maxY
    case .left:
      return screen.visibleFrameCG.minX - screen.frameCG.minX
    case .right:
      return screen.frameCG.maxX - screen.visibleFrameCG.maxX
    }
  }
}
