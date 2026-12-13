import AppKit
import XCTest
@testable import FourGesture

@MainActor
final class WindowOwnerTests: XCTestCase {
    private static let probeSize = CGSize(width: 24, height: 24)
    private static let probeInset: CGFloat = 12
    private static let hitTestableAlpha: CGFloat = 0.1
    private static let orderingTimeout: TimeInterval = 2
    private static let pollInterval = Duration.milliseconds(10)

    func testPassThroughOverlayIsSkippedForTheWindowBelowIt() async throws {
        guard let screen = NSScreen.screens.first else {
            throw XCTSkip("A screen is needed to order windows.")
        }
        let ownProcessIdentifier = ProcessInfo.processInfo.processIdentifier
        let frame = CGRect(
            origin: CGPoint(x: screen.visibleFrame.minX + Self.probeInset, y: screen.visibleFrame.minY + Self.probeInset),
            size: Self.probeSize
        )
        let center = NSPoint(x: frame.midX, y: frame.midY)
        let displayPoint = CGPoint(x: center.x, y: ScreenCoordinates.primaryScreenHeight - center.y)
        let window = makeClickableWindow(frame: frame)
        let overlay = GestureFeedbackOverlay.makePanel(contentView: NSView())
        overlay.setFrame(frame, display: false)
        defer {
            window.orderOut(nil)
            overlay.orderOut(nil)
        }

        window.orderFrontRegardless()
        let isOwnWindowReported = await waitUntil {
            WindowOwner.ofWindowReceivingClicks(at: displayPoint)?.processIdentifier == ownProcessIdentifier
        }
        XCTAssertTrue(isOwnWindowReported, "An own window that takes clicks must be reported as this process.")

        overlay.orderFrontRegardless()
        let isOverlayShown = await waitUntil { Self.isOnScreen(overlay) }
        XCTAssertTrue(isOverlayShown)
        XCTAssertEqual(NSWindow.windowNumber(at: center, belowWindowWithWindowNumber: Int(kCGNullWindowID)), window.windowNumber)
        XCTAssertEqual(WindowOwner.ofWindowReceivingClicks(at: displayPoint)?.processIdentifier, ownProcessIdentifier)

        window.orderOut(nil)
        let isWindowHidden = await waitUntil { !Self.isOnScreen(window) }
        XCTAssertTrue(isWindowHidden)
        XCTAssertNotEqual(NSWindow.windowNumber(at: center, belowWindowWithWindowNumber: Int(kCGNullWindowID)), overlay.windowNumber)
        XCTAssertNotEqual(WindowOwner.ofWindowReceivingClicks(at: displayPoint)?.processIdentifier, ownProcessIdentifier)
    }

    private func makeClickableWindow(frame: CGRect) -> NSWindow {
        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        window.alphaValue = Self.hitTestableAlpha
        window.level = .modalPanel
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.isReleasedWhenClosed = false
        window.setFrame(frame, display: false)
        return window
    }

    private func waitUntil(_ condition: () -> Bool) async -> Bool {
        let deadline = ProcessInfo.processInfo.systemUptime + Self.orderingTimeout
        while !condition() {
            guard ProcessInfo.processInfo.systemUptime < deadline else {
                return false
            }
            try? await Task.sleep(for: Self.pollInterval)
        }
        return true
    }

    private static func isOnScreen(_ window: NSWindow) -> Bool {
        let description = (CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(window.windowNumber)) as? [[String: Any]])?.first
        return description?[kCGWindowIsOnscreen as String] as? Bool == true
    }
}
