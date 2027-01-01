import AppKit
import ApplicationServices
import GestureCore
import OSLog

@MainActor
final class AccessibilityWindowController: WindowControlling, ManipulatedWindowAccessing {
    private static let fullScreenAttribute = "AXFullScreen"
    private static let tabGroupSearchDepth = 6
    private static let selectedTabValue = 1
    private static let enhancedInterfaceAttribute = "AXEnhancedUserInterface"

    private let ownProcessIdentifier = ProcessInfo.processInfo.processIdentifier
    private var placementMemory = WindowPlacementMemory<AccessibilityElement>()
    private var ownPlacementMemory = WindowPlacementMemory<ObjectIdentifier>()
    private var grabbedWindow: AccessibilityElement?

    var cursorLocation: CGPoint {
        ScreenCoordinates.cursorLocation
    }

    var grabbedWindowFrame: CGRect? {
        grabbedWindow?.frame
    }

    func activateWindowUnderCursor() -> Bool {
        guard let element = elementUnderCursor(), let processIdentifier = element.processIdentifier else {
            return false
        }
        if let window = Self.window(containing: element), activate(window) {
            return true
        }
        return processIdentifier == NSWorkspace.shared.frontmostApplication?.processIdentifier
    }

    func toggleFullScreen(_ target: WindowTarget) -> Bool {
        guard let window = window(for: target) else {
            return false
        }
        if window.isSettable(Self.fullScreenAttribute), let isFullScreen = window.value(Self.fullScreenAttribute) as? Bool {
            return window.set(Self.fullScreenAttribute, to: NSNumber(value: !isFullScreen))
        }
        return window.child(kAXFullScreenButtonAttribute)?.perform(kAXPressAction) ?? false
    }

    func minimize(_ target: WindowTarget) {
        guard let window = window(for: target) else {
            return
        }
        if window.isSettable(kAXMinimizedAttribute), window.set(kAXMinimizedAttribute, to: NSNumber(value: true)) {
            return
        }
        window.child(kAXMinimizeButtonAttribute)?.perform(kAXPressAction)
    }

    func zoom(_ target: WindowTarget) {
        window(for: target)?.child(kAXZoomButtonAttribute)?.perform(kAXPressAction)
    }

    func place(_ placement: WindowPlacement, _ target: WindowTarget) {
        guard let window = window(for: target), let currentFrame = window.frame,
              let visibleFrame = ScreenCoordinates.visibleFrameOfCursorScreen()
        else {
            return
        }
        place(placement, window, currentFrame: currentFrame, in: visibleFrame)
    }

    func arrangeFocusedWindow(_ placement: WindowPlacement?) -> Bool {
        if NSWorkspace.shared.frontmostApplication?.processIdentifier == ownProcessIdentifier {
            return arrangeOwnWindow(placement)
        }
        guard let window = frontmostFocusedWindow(), let currentFrame = window.frame else {
            return false
        }
        guard let placement else {
            restorePlacement(.frontmost)
            return true
        }
        let screens = ScreenCoordinates.visibleFrames
        guard let index = WindowPlacementGeometry.indexOfScreen(holding: currentFrame, among: screens) else {
            return false
        }
        return place(placement, window, currentFrame: currentFrame, in: screens[index])
    }

    private func arrangeOwnWindow(_ placement: WindowPlacement?) -> Bool {
        guard let window = NSApplication.shared.keyWindow, window.styleMask.contains(.resizable) else {
            return false
        }
        let height = ScreenCoordinates.primaryScreenHeight
        let currentFrame = ScreenCoordinates.displayRect(fromAppKitRect: window.frame, primaryScreenHeight: height)
        let identifier = ObjectIdentifier(window)
        let show = { (frame: CGRect) in
            window.setFrame(ScreenCoordinates.displayRect(fromAppKitRect: frame, primaryScreenHeight: height), display: true)
            return ScreenCoordinates.displayRect(fromAppKitRect: window.frame, primaryScreenHeight: height)
        }
        guard let placement else {
            _ = ownPlacementMemory.restorationFrame(for: identifier, currentFrame: currentFrame).map(show)
            return true
        }
        let screens = ScreenCoordinates.visibleFrames
        guard let index = WindowPlacementGeometry.indexOfScreen(holding: currentFrame, among: screens) else {
            return false
        }
        let placed = show(targetFrame(for: placement, currentFrame: currentFrame, screens: screens, screen: screens[index]))
        ownPlacementMemory.recordPlacement(of: identifier, from: currentFrame, to: placed)
        return true
    }

    @discardableResult
    private func place(
        _ placement: WindowPlacement,
        _ window: AccessibilityElement,
        currentFrame: CGRect,
        in visibleFrame: CGRect
    ) -> Bool {
        let screens = ScreenCoordinates.visibleFrames
        let frame = targetFrame(for: placement, currentFrame: currentFrame, screens: screens, screen: visibleFrame)
        guard setFrame(frame, of: window), var placedFrame = window.frame else {
            Logger.coreWindows.coreLog(.info, "window placement was refused")
            return false
        }
        if let screen = screens.first(where: { $0.contains(CGPoint(x: frame.midX, y: frame.midY)) }) {
            let insideFrame = WindowPlacementGeometry.keptInside(placedFrame, in: screen)
            if insideFrame.origin != placedFrame.origin, window.setPosition(insideFrame.origin) {
                placedFrame = window.frame ?? insideFrame
            }
        }
        placementMemory.recordPlacement(of: window, from: currentFrame, to: placedFrame)
        return true
    }

    private func targetFrame(
        for placement: WindowPlacement,
        currentFrame: CGRect,
        screens: [CGRect],
        screen: CGRect
    ) -> CGRect {
        let step = placement == .nextDisplay ? 1 : placement == .previousDisplay ? screens.count - 1 : 0
        guard step > 0, let index = WindowPlacementGeometry.indexOfScreen(holding: currentFrame, among: screens) else {
            return WindowPlacementGeometry.frame(for: placement, in: screen, current: currentFrame)
        }
        return WindowPlacementGeometry.moved(currentFrame, from: screens[index], to: screens[(index + step) % screens.count])
    }

    func restorePlacement(_ target: WindowTarget) {
        guard let window = window(for: target), let currentFrame = window.frame,
              let originalFrame = placementMemory.restorationFrame(for: window, currentFrame: currentFrame)
        else {
            return
        }
        setFrame(originalFrame, of: window)
    }

    func closeAllWindows(ofApplication bundleIdentifier: String) {
        for application in NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier) {
            let applicationElement = AccessibilityElement(AXUIElementCreateApplication(application.processIdentifier))
            for window in applicationElement.children(kAXWindowsAttribute) {
                window.child(kAXCloseButtonAttribute)?.perform(kAXPressAction)
            }
        }
    }

    func selectTabUnderCursor() {
        let cursor = cursorLocation
        guard let tabGroup = windowUnderCursor()?.firstDescendant(withRole: kAXTabGroupRole, depth: Self.tabGroupSearchDepth) else {
            return
        }
        let tabs = tabGroup.children(kAXTabsAttribute)
        let tabUnderCursor = (tabs.isEmpty ? tabGroup.children(kAXChildrenAttribute) : tabs).first { tab in
            tab.frame.map { $0.minX <= cursor.x && cursor.x < $0.maxX } ?? false
        }
        guard let tabUnderCursor, tabUnderCursor.value(kAXValueAttribute) as? Int != Self.selectedTabValue else {
            return
        }
        tabUnderCursor.perform(kAXPressAction)
    }

    func grabWindowUnderCursor(for mode: WindowManipulationMode) -> CGRect? {
        guard let window = windowUnderCursor(), window.isSettable(mode.attribute), let frame = window.frame else {
            return nil
        }
        activate(window)
        grabbedWindow = window
        return frame
    }

    func canManipulateGrabbedWindow(in mode: WindowManipulationMode) -> Bool {
        grabbedWindow?.isSettable(mode.attribute) ?? false
    }

    func moveGrabbedWindow(to origin: CGPoint) -> Bool {
        grabbedWindow?.setPosition(origin) ?? false
    }

    func resizeGrabbedWindow(to size: CGSize) -> CGSize? {
        guard let grabbedWindow, grabbedWindow.setSize(size) else {
            return nil
        }
        return grabbedWindow.size
    }

    func releaseGrabbedWindow() {
        grabbedWindow = nil
    }

    func indicatorLocation(forCursorAt location: CGPoint) -> CGPoint {
        ScreenCoordinates.appKitPoint(fromDisplayPoint: location, primaryScreenHeight: ScreenCoordinates.primaryScreenHeight)
    }

    private func window(for target: WindowTarget) -> AccessibilityElement? {
        switch target {
        case .underCursor:
            windowUnderCursor()
        case .frontmost:
            frontmostFocusedWindow()
        }
    }

    private func windowUnderCursor() -> AccessibilityElement? {
        elementUnderCursor().flatMap(Self.window(containing:))
    }

    private func elementUnderCursor() -> AccessibilityElement? {
        let location = cursorLocation
        guard let owner = WindowOwner.ofWindowReceivingClicks(at: location),
              owner.processIdentifier != ownProcessIdentifier
        else {
            return nil
        }
        return AccessibilityElement(AXUIElementCreateApplication(owner.processIdentifier)).element(at: location)
    }

    private static func window(containing element: AccessibilityElement) -> AccessibilityElement? {
        element.role == kAXWindowRole ? element : element.child(kAXWindowAttribute)
    }

    private func frontmostFocusedWindow() -> AccessibilityElement? {
        guard let application = NSWorkspace.shared.frontmostApplication,
              application.processIdentifier != ownProcessIdentifier
        else {
            return nil
        }
        return AccessibilityElement(AXUIElementCreateApplication(application.processIdentifier))
            .child(kAXFocusedWindowAttribute)
    }

    @discardableResult
    private func activate(_ window: AccessibilityElement) -> Bool {
        window.perform(kAXRaiseAction)
        guard let processIdentifier = window.processIdentifier else {
            return false
        }
        return AccessibilityElement(AXUIElementCreateApplication(processIdentifier))
            .set(kAXFrontmostAttribute, to: NSNumber(value: true))
    }

    @discardableResult
    private func setFrame(_ frame: CGRect, of window: AccessibilityElement) -> Bool {
        guard window.isSettable(kAXPositionAttribute), window.isSettable(kAXSizeAttribute) else {
            return false
        }
        let application = window.processIdentifier.map { AccessibilityElement(AXUIElementCreateApplication($0)) }
        let isEnhanced = application?.value(Self.enhancedInterfaceAttribute) as? Bool == true
        if isEnhanced {
            application?.set(Self.enhancedInterfaceAttribute, to: NSNumber(value: false))
        }
        defer {
            if isEnhanced {
                application?.set(Self.enhancedInterfaceAttribute, to: NSNumber(value: true))
            }
        }
        window.setSize(frame.size)
        let isMoved = window.setPosition(frame.origin)
        let isResized = window.setSize(frame.size)
        return isMoved && isResized
    }
}

private struct AccessibilityElement: Hashable {
    private static let messagingTimeout: Float = 1
    private static let opaqueRoles: Set<String> = [kAXScrollAreaRole, "AXWebArea"]

    let element: AXUIElement

    init(_ element: AXUIElement) {
        AXUIElementSetMessagingTimeout(element, Self.messagingTimeout)
        self.element = element
    }

    static func == (lhs: AccessibilityElement, rhs: AccessibilityElement) -> Bool {
        CFEqual(lhs.element, rhs.element)
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(CFHash(element))
    }

    var processIdentifier: pid_t? {
        var processIdentifier: pid_t = 0
        return AXUIElementGetPid(element, &processIdentifier) == .success ? processIdentifier : nil
    }

    var role: String? {
        value(kAXRoleAttribute) as? String
    }

    var size: CGSize? {
        structValue(kAXSizeAttribute, type: .cgSize, initial: CGSize.zero)
    }

    var frame: CGRect? {
        guard let position = structValue(kAXPositionAttribute, type: .cgPoint, initial: CGPoint.zero), let size else {
            return nil
        }
        return CGRect(origin: position, size: size)
    }

    func value(_ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success ? value : nil
    }

    func element(at location: CGPoint) -> AccessibilityElement? {
        var hitElement: AXUIElement?
        guard AXUIElementCopyElementAtPosition(element, Float(location.x), Float(location.y), &hitElement) == .success,
              let hitElement
        else {
            return nil
        }
        return AccessibilityElement(hitElement)
    }

    func child(_ attribute: String) -> AccessibilityElement? {
        value(attribute).flatMap(Self.element(from:))
    }

    func children(_ attribute: String) -> [AccessibilityElement] {
        (value(attribute) as? [AnyObject])?.compactMap(Self.element(from:)) ?? []
    }

    func firstDescendant(withRole role: String, depth: Int) -> AccessibilityElement? {
        var level = children(kAXChildrenAttribute)
        for _ in 0..<depth {
            if let match = level.first(where: { $0.role == role }) {
                return match
            }
            level = level
                .filter { !Self.opaqueRoles.contains($0.role ?? "") }
                .flatMap { $0.children(kAXChildrenAttribute) }
        }
        return nil
    }

    func isSettable(_ attribute: String) -> Bool {
        var isSettable = DarwinBoolean(false)
        return AXUIElementIsAttributeSettable(element, attribute as CFString, &isSettable) == .success
            && isSettable.boolValue
    }

    @discardableResult
    func set(_ attribute: String, to value: CFTypeRef) -> Bool {
        AXUIElementSetAttributeValue(element, attribute as CFString, value) == .success
    }

    @discardableResult
    func perform(_ action: String) -> Bool {
        AXUIElementPerformAction(element, action as CFString) == .success
    }

    @discardableResult
    func setPosition(_ position: CGPoint) -> Bool {
        var position = position
        return AXValueCreate(.cgPoint, &position).map { set(kAXPositionAttribute, to: $0) } ?? false
    }

    @discardableResult
    func setSize(_ size: CGSize) -> Bool {
        var size = size
        return AXValueCreate(.cgSize, &size).map { set(kAXSizeAttribute, to: $0) } ?? false
    }

    private func structValue<Value: BitwiseCopyable>(_ attribute: String, type: AXValueType, initial: Value) -> Value? {
        guard let value = value(attribute), CFGetTypeID(value) == AXValueGetTypeID() else {
            return nil
        }
        var result = initial
        return AXValueGetValue(unsafeDowncast(value, to: AXValue.self), type, &result) ? result : nil
    }

    private static func element(from value: CFTypeRef) -> AccessibilityElement? {
        guard CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }
        return AccessibilityElement(unsafeDowncast(value, to: AXUIElement.self))
    }
}

extension WindowManipulationMode {
    fileprivate var attribute: String {
        switch self {
        case .move:
            kAXPositionAttribute
        case .resize:
            kAXSizeAttribute
        }
    }
}
