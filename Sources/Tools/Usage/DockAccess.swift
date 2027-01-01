import AppKit
import ApplicationServices

enum DockAccess {
  static func isTrusted() -> Bool {
    AXIsProcessTrusted()
  }

  /// Accessibility로 Dock 앱의 아이콘 목록(AXList) 사각형을 읽는다. 좌표는 좌상단 원점의 CG 전역 좌표.
  static func dockListRectCG() -> CGRect? {
    guard AXIsProcessTrusted() else { return nil }
    guard let dock = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.dock").first else {
      return nil
    }
    let appElement = AXUIElementCreateApplication(dock.processIdentifier)
    var childrenRef: CFTypeRef?
    guard AXUIElementCopyAttributeValue(appElement, kAXChildrenAttribute as CFString, &childrenRef) == .success,
          let children = childrenRef as? [AXUIElement] else {
      return nil
    }
    for child in children {
      var roleRef: CFTypeRef?
      guard AXUIElementCopyAttributeValue(child, kAXRoleAttribute as CFString, &roleRef) == .success,
            (roleRef as? String) == (kAXListRole as String) else {
        continue
      }
      var positionRef: CFTypeRef?
      var sizeRef: CFTypeRef?
      guard AXUIElementCopyAttributeValue(child, kAXPositionAttribute as CFString, &positionRef) == .success,
            AXUIElementCopyAttributeValue(child, kAXSizeAttribute as CFString, &sizeRef) == .success,
            let positionValue = positionRef,
            let sizeValue = sizeRef,
            CFGetTypeID(positionValue) == AXValueGetTypeID(),
            CFGetTypeID(sizeValue) == AXValueGetTypeID() else {
        continue
      }
      var position = CGPoint.zero
      var size = CGSize.zero
      guard AXValueGetValue(positionValue as! AXValue, .cgPoint, &position),
            AXValueGetValue(sizeValue as! AXValue, .cgSize, &size) else {
        continue
      }
      return CGRect(origin: position, size: size)
    }
    return nil
  }
}
