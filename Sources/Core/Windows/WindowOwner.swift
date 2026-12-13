import AppKit
import CoreGraphics

struct WindowOwner: Equatable, Sendable {
    var processIdentifier: pid_t
    var bundleIdentifier: String?

    @MainActor
    static func ofWindowReceivingClicks(at displayPoint: CGPoint) -> WindowOwner? {
        let appKitPoint = ScreenCoordinates.appKitPoint(
            fromDisplayPoint: displayPoint,
            primaryScreenHeight: ScreenCoordinates.primaryScreenHeight
        )
        let windowNumber = NSWindow.windowNumber(at: appKitPoint, belowWindowWithWindowNumber: Int(kCGNullWindowID))
        guard let windowID = CGWindowID(exactly: windowNumber), windowID != kCGNullWindowID,
              let window = (CGWindowListCopyWindowInfo(.optionIncludingWindow, windowID) as? [[String: Any]])?.first,
              let processIdentifier = window[kCGWindowOwnerPID as String] as? pid_t
        else {
            return nil
        }
        return WindowOwner(
            processIdentifier: processIdentifier,
            bundleIdentifier: NSRunningApplication(processIdentifier: processIdentifier)?.bundleIdentifier
        )
    }
}
