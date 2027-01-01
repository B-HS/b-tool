import AppKit
import SwiftUI

final class DockPanel: NSPanel {
  init() {
    super.init(
      contentRect: NSRect(x: 0, y: 0, width: 360, height: 60),
      styleMask: [.borderless, .nonactivatingPanel],
      backing: .buffered,
      defer: false
    )
    isFloatingPanel = false
    becomesKeyOnlyIfNeeded = false
    hidesOnDeactivate = false
    isReleasedWhenClosed = false
    canHide = false
    isOpaque = false
    backgroundColor = .clear
    hasShadow = true
    isMovable = false
    ignoresMouseEvents = false
    animationBehavior = .none
    collectionBehavior = [
      .canJoinAllSpaces,
      .fullScreenAuxiliary,
      .stationary,
      .ignoresCycle,
      .canJoinAllApplications,
    ]
    level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.dockWindow)) - 1)
    isExcludedFromWindowsMenu = true
  }

  override var canBecomeKey: Bool { true }
  override var canBecomeMain: Bool { false }
}

@MainActor
final class PanelContextMenuTarget: NSObject {
  var refreshHandler: (() -> Void)?
  var openAccountManagerHandler: (() -> Void)?
  var hidePanelHandler: (() -> Void)?

  @objc func refreshNow(_ sender: Any?) {
    refreshHandler?()
  }

  @objc func openAccountManager(_ sender: Any?) {
    openAccountManagerHandler?()
  }

  @objc func hidePanel(_ sender: Any?) {
    hidePanelHandler?()
  }
}

final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
  var contextMenuProvider: (() -> NSMenu?)?

  override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

  override func rightMouseDown(with event: NSEvent) {
    if let menu = contextMenuProvider?() {
      NSMenu.popUpContextMenu(menu, with: event, for: self)
    } else {
      super.rightMouseDown(with: event)
    }
  }

  override func menu(for event: NSEvent) -> NSMenu? {
    contextMenuProvider?() ?? super.menu(for: event)
  }
}
