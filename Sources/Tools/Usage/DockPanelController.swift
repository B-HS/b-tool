import AppKit
import Combine
import SwiftUI
import UsageCore
import UsagePanel

@MainActor
final class DockPanelController {
  private let appState: AppState
  private let widgetRegistry: PanelWidgetRegistry
  private let actions: PanelActions
  private let panel: DockPanel
  private let hostingView: FirstMouseHostingView<DockPanelRootView>
  private let contextMenuTarget = PanelContextMenuTarget()

  private var cancellables = Set<AnyCancellable>()
  private var workspaceObservers: [NSObjectProtocol] = []
  private var notificationObservers: [NSObjectProtocol] = []
  private var distributedObservers: [NSObjectProtocol] = []
  private var timer: Timer?
  private var debounceWorkItem: DispatchWorkItem?
  private var isStarted = false
  private var lastAppliedFrame: NSRect = .zero
  private let debugLogging = ProcessInfo.processInfo.environment["USAGER_DEBUG_LOG"] == "1"
  private var lastDebugLine = ""

  init(
    appState: AppState,
    widgetRegistry: PanelWidgetRegistry,
    actions: PanelActions,
    onHide: @escaping () -> Void
  ) {
    self.appState = appState
    self.widgetRegistry = widgetRegistry
    self.actions = actions
    self.panel = DockPanel()
    let rootView = DockPanelRootView(appState: appState, widgetRegistry: widgetRegistry, actions: actions)
    self.hostingView = FirstMouseHostingView(rootView: rootView)
    hostingView.autoresizingMask = [.width, .height]
    hostingView.frame = NSRect(x: 0, y: 0, width: 360, height: 60)
    panel.contentView = hostingView
    panel.alphaValue = CGFloat(appState.panelOpacity)
    contextMenuTarget.refreshHandler = actions.refreshNow
    contextMenuTarget.openAccountManagerHandler = actions.openAccountManager
    contextMenuTarget.hidePanelHandler = onHide
    hostingView.contextMenuProvider = { [weak self] in
      self?.makePanelContextMenu()
    }
    subscribe()
  }

  private func subscribe() {
    appState.$isPanelVisible
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in self?.scheduleUpdate() }
      .store(in: &cancellables)
    appState.$panelSide
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in self?.scheduleUpdate() }
      .store(in: &cancellables)
    appState.$layoutRevision
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in self?.scheduleUpdate() }
      .store(in: &cancellables)
    appState.$panelHeightOverride
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in self?.updatePanel() }
      .store(in: &cancellables)
    appState.$panelHorizontalOffset
      .receive(on: DispatchQueue.main)
      .sink { [weak self] _ in self?.updatePanel() }
      .store(in: &cancellables)
    appState.$panelOpacity
      .receive(on: DispatchQueue.main)
      .sink { [weak self] value in
        self?.panel.alphaValue = CGFloat(value)
      }
      .store(in: &cancellables)
  }

  func start() {
    guard !isStarted else { return }
    isStarted = true

    let workspaceCenter = NSWorkspace.shared.notificationCenter
    for name in [
      NSWorkspace.activeSpaceDidChangeNotification,
      NSWorkspace.didActivateApplicationNotification,
      NSWorkspace.didWakeNotification,
    ] {
      workspaceObservers.append(
        workspaceCenter.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
          guard let self else { return }
          Task { @MainActor in self.scheduleUpdate() }
        }
      )
    }

    notificationObservers.append(
      NotificationCenter.default.addObserver(
        forName: NSApplication.didChangeScreenParametersNotification,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        guard let self else { return }
        Task { @MainActor in self.scheduleUpdate() }
      }
    )

    distributedObservers.append(
      DistributedNotificationCenter.default().addObserver(
        forName: Notification.Name("com.apple.dock.prefchanged"),
        object: nil,
        queue: .main
      ) { [weak self] _ in
        guard let self else { return }
        Task { @MainActor in self.scheduleUpdate() }
      }
    )

    let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
      guard let self else { return }
      Task { @MainActor in self.updatePanel() }
    }
    RunLoop.main.add(timer, forMode: .common)
    self.timer = timer

    updatePanel()
  }

  func stop() {
    timer?.invalidate()
    timer = nil
    debounceWorkItem?.cancel()
    debounceWorkItem = nil
    for observer in workspaceObservers {
      NSWorkspace.shared.notificationCenter.removeObserver(observer)
    }
    workspaceObservers.removeAll()
    for observer in notificationObservers {
      NotificationCenter.default.removeObserver(observer)
    }
    notificationObservers.removeAll()
    for observer in distributedObservers {
      DistributedNotificationCenter.default().removeObserver(observer)
    }
    distributedObservers.removeAll()
    if panel.isVisible {
      panel.orderOut(nil)
    }
    isStarted = false
  }

  func repositionNow() {
    updatePanel()
  }

  func widgetsDidChange() {
    scheduleUpdate()
  }

  private func scheduleUpdate() {
    debounceWorkItem?.cancel()
    let item = DispatchWorkItem { [weak self] in
      guard let self else { return }
      Task { @MainActor in self.updatePanel() }
    }
    debounceWorkItem = item
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.08, execute: item)
  }

  private func updatePanel() {
    let screens = NSScreen.screens
    let primaryHeight = screens.first(where: { $0.frame.origin == .zero })?.frame.height
      ?? screens.first?.frame.height
      ?? 0
    let geometries = screens.map { screen -> ScreenGeometry in
      let frame = screen.frame
      let visible = screen.visibleFrame
      return ScreenGeometry(
        frameCG: CGRect(x: frame.minX, y: primaryHeight - frame.maxY, width: frame.width, height: frame.height),
        visibleFrameCG: CGRect(x: visible.minX, y: primaryHeight - visible.maxY, width: visible.width, height: visible.height),
        isPrimary: screen.frame.origin == .zero
      )
    }

    let preferences = currentDockPreferences()
    let axRect = DockAccess.dockListRectCG()
    let trusted = DockAccess.isTrusted()
    let leadingWidths = widgetRegistry.widgets(in: .leading).map { $0.fixedWidth ?? 36 }
    let trailingWidths = widgetRegistry.widgets(in: .trailing).map { $0.fixedWidth ?? PanelSizing.refreshWidgetWidth }
    let desiredWidth = PanelSizing.desiredWidth(
      cardCount: appState.panelModel.cards.count,
      leadingWidths: leadingWidths,
      trailingWidths: trailingWidths
    )
    let placement = DockGeometry.place(DockPlacementRequest(
      screens: geometries,
      dockListRectCG: axRect,
      preferences: preferences,
      preferredSide: appState.panelSide,
      panelDesiredWidth: desiredWidth,
      panelHeightOverride: appState.panelHeightOverride,
      panelHorizontalOffset: appState.panelHorizontalOffset
    ))
    let autoDockHeight = placement.orientation == .bottom ? placement.dockFrameCG.height : placement.dockFrameCG.width
    appState.setDockPanelHeight(autoDockHeight)

    let status = placementStatus(placement: placement, preferences: preferences, trusted: trusted)
    appState.setDockPlacementStatus(status)

    let debugLine = "hidden=\(placement.isHidden) precise=\(placement.usesPreciseDockFrame) orientation=\(placement.orientation.rawValue) ax=\(axRect.map { "\($0)" } ?? "nil") dock=\(placement.dockFrameCG) panel=\(placement.panelFrameCG) visible=\(appState.isPanelVisible) trusted=\(trusted)"
    if debugLine != lastDebugLine {
      lastDebugLine = debugLine
      debugLog(debugLine)
    }

    let shouldShow = appState.isPanelVisible && !placement.isHidden && !geometries.isEmpty
    guard shouldShow else {
      if panel.isVisible {
        panel.orderOut(nil)
      }
      appState.setPanelOnScreen(false)
      return
    }

    let nsFrame = NSRect(
      x: placement.panelFrameCG.minX,
      y: primaryHeight - placement.panelFrameCG.maxY,
      width: placement.panelFrameCG.width,
      height: placement.panelFrameCG.height
    )
    if lastAppliedFrame != nsFrame || panel.frame != nsFrame {
      lastAppliedFrame = nsFrame
      panel.setFrame(nsFrame, display: true)
      hostingView.frame = NSRect(origin: .zero, size: nsFrame.size)
    }
    if !panel.isVisible {
      panel.orderFrontRegardless()
      debugLog("panel shown frame=\(panel.frame) level=\(panel.level.rawValue)")
    }
    appState.setPanelOnScreen(true)
  }

  private func makePanelContextMenu() -> NSMenu {
    let menu = NSMenu()
    menu.autoenablesItems = false

    let refresh = NSMenuItem(
      title: String(localized: "지금 새로고침"),
      action: #selector(PanelContextMenuTarget.refreshNow(_:)),
      keyEquivalent: ""
    )
    refresh.target = contextMenuTarget
    refresh.isEnabled = true
    menu.addItem(refresh)

    menu.addItem(.separator())
    let next = appState.panelModel.nextRefreshAt
    let countdown = next.map { UsageFormatter.countdown(until: $0, now: Date()) } ?? String(localized: "대기")
    let info = NSMenuItem(title: String(localized: "다음 자동 새로고침: \(countdown)"), action: nil, keyEquivalent: "")
    info.isEnabled = false
    menu.addItem(info)

    menu.addItem(.separator())
    let accounts = NSMenuItem(
      title: String(localized: "계정 관리…"),
      action: #selector(PanelContextMenuTarget.openAccountManager(_:)),
      keyEquivalent: ""
    )
    accounts.target = contextMenuTarget
    accounts.isEnabled = true
    menu.addItem(accounts)

    let hide = NSMenuItem(
      title: String(localized: "패널 숨기기"),
      action: #selector(PanelContextMenuTarget.hidePanel(_:)),
      keyEquivalent: ""
    )
    hide.target = contextMenuTarget
    hide.isEnabled = true
    menu.addItem(hide)
    return menu
  }

  private func debugLog(_ text: String) {
    guard debugLogging else { return }
    FileHandle.standardError.write(Data(("[Usager] " + text + "\n").utf8))
  }

  private func placementStatus(placement: DockPlacement, preferences: DockPreferences, trusted: Bool) -> DockPlacementStatus {
    let summary: String
    if placement.isHidden {
      if preferences.autohide && !placement.usesPreciseDockFrame {
        summary = String(localized: "Dock 이 자동으로 숨겨져 있고 손쉬운 사용 권한이 없어 패널을 숨겼습니다.")
      } else {
        summary = String(localized: "Dock 옆에 자리가 모자라 패널을 숨겼습니다.")
      }
    } else if placement.usesPreciseDockFrame {
      summary = String(localized: "Dock 위치에 맞춰 붙였습니다.")
    } else if trusted {
      summary = String(localized: "Dock 위치를 읽지 못해 화면 가장자리에 맞췄습니다.")
    } else {
      summary = String(localized: "손쉬운 사용 권한이 없어 Dock 위치를 어림해 붙였습니다.")
    }
    return DockPlacementStatus(
      usesPreciseDockFrame: placement.usesPreciseDockFrame,
      isAccessibilityTrusted: trusted,
      summary: summary
    )
  }

  private func currentDockPreferences() -> DockPreferences {
    let defaults = UserDefaults(suiteName: "com.apple.dock")
    let orientation = defaults?.string(forKey: "orientation").flatMap(DockOrientation.init(rawValue:)) ?? .bottom
    let autohide = defaults?.bool(forKey: "autohide") ?? false
    let rawTileSize = CGFloat(defaults?.double(forKey: "tilesize") ?? 0)
    let tilesize = rawTileSize > 0 ? rawTileSize : 48
    let magnification = defaults?.bool(forKey: "magnification") ?? false
    let largesize = CGFloat(defaults?.double(forKey: "largesize") ?? 0)
    let persistentApps = defaults?.array(forKey: "persistent-apps")?.count ?? 0
    let persistentOthers = defaults?.array(forKey: "persistent-others")?.count ?? 0
    let showRecents = defaults?.bool(forKey: "show-recents") ?? false
    let recentCount = showRecents ? (defaults?.array(forKey: "recent-apps")?.count ?? 0) : 0
    return DockPreferences(
      orientation: orientation,
      autohide: autohide,
      tilesize: tilesize,
      magnification: magnification,
      largesize: largesize,
      persistentAppCount: persistentApps,
      persistentOtherCount: persistentOthers,
      recentAppCount: recentCount
    )
  }
}
