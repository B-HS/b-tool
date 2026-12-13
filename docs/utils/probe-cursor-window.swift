import AppKit
import ApplicationServices

final class ThreadReportingView: NSView {
    override func accessibilityHitTest(_ point: NSPoint) -> Any? {
        report("    own accessibilityHitTest ran on main thread: \(Thread.isMainThread)")
        return super.accessibilityHitTest(point)
    }
}

func report(_ line: String) {
    FileHandle.standardOutput.write(Data((line + "\n").utf8))
}

func displayPoint(_ point: NSPoint) -> CGPoint {
    CGPoint(x: point.x, y: (NSScreen.screens.first?.frame.height ?? 0) - point.y)
}

func describeWindow(number: Int) -> String {
    guard let info = (CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(number)) as? [[String: Any]])?.first else {
        return "none"
    }
    let pid = info[kCGWindowOwnerPID as String] as? pid_t ?? -1
    let layer = info[kCGWindowLayer as String] as? Int ?? -1
    let owner = info[kCGWindowOwnerName as String] as? String ?? "-"
    return "window=\(number) pid=\(pid) owner=\(owner) layer=\(layer)"
}

func hitTest(_ application: AXUIElement, at point: CGPoint) -> String {
    var element: AXUIElement?
    let result = AXUIElementCopyElementAtPosition(application, Float(point.x), Float(point.y), &element)
    guard result == .success, let element else {
        return "AXError \(result.rawValue)"
    }
    var pid: pid_t = 0
    var role: CFTypeRef?
    AXUIElementGetPid(element, &pid)
    AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role)
    return "pid=\(pid) role=\(role as? String ?? "-")"
}

@MainActor
func ownerFirstProcess(at point: NSPoint) -> pid_t? {
    let number = NSWindow.windowNumber(at: point, belowWindowWithWindowNumber: 0)
    guard let windowID = CGWindowID(exactly: number), windowID != kCGNullWindowID,
          let info = (CGWindowListCopyWindowInfo(.optionIncludingWindow, windowID) as? [[String: Any]])?.first
    else {
        return nil
    }
    return info[kCGWindowOwnerPID as String] as? pid_t
}

@MainActor
func run(mode: String, window: NSWindow, overlay: NSPanel) async {
    let ownProcess = ProcessInfo.processInfo.processIdentifier
    let windowOnly = NSPoint(x: window.frame.minX + 20, y: window.frame.midY)
    let windowUnderOverlay = NSPoint(x: window.frame.maxX - 20, y: overlay.frame.midY)
    let overlayOnly = NSPoint(x: overlay.frame.maxX - 20, y: overlay.frame.midY)
    report("own pid=\(ownProcess) window=\(window.windowNumber) overlay=\(overlay.windowNumber)")
    switch mode {
    case "windows":
        for (name, point) in [("window only", windowOnly), ("window under overlay", windowUnderOverlay), ("overlay only", overlayOnly)] {
            report("[\(name)] windowNumberAtPoint -> \(describeWindow(number: NSWindow.windowNumber(at: point, belowWindowWithWindowNumber: 0)))")
        }
    case "in-process":
        let point = displayPoint(windowOnly)
        report("[main thread] system-wide hit test on own window")
        report("    -> \(hitTest(AXUIElementCreateSystemWide(), at: point))")
        let backgroundResult = await withCheckedContinuation { continuation in
            DispatchQueue(label: "probe.cursor-application").async {
                report("[background queue] system-wide hit test on own window")
                continuation.resume(returning: hitTest(AXUIElementCreateSystemWide(), at: point))
            }
        }
        report("    -> \(backgroundResult)")
    case "compare":
        guard let screen = NSScreen.screens.first else {
            return
        }
        var matched = 0
        var differing = 0
        for column in 0..<10 {
            for row in 0..<8 {
                let point = NSPoint(
                    x: screen.frame.minX + (CGFloat(column) + 0.5) * screen.frame.width / 10,
                    y: screen.frame.minY + (CGFloat(row) + 0.5) * screen.frame.height / 8
                )
                guard let owner = ownerFirstProcess(at: point), owner != ownProcess else {
                    continue
                }
                let systemWide = hitTest(AXUIElementCreateSystemWide(), at: displayPoint(point))
                let ownerFirst = hitTest(AXUIElementCreateApplication(owner), at: displayPoint(point))
                if systemWide == ownerFirst {
                    matched += 1
                } else {
                    differing += 1
                    report("differs at \(displayPoint(point)): system-wide \(systemWide), owner-first \(ownerFirst)")
                }
            }
        }
        report("system-wide and owner-first hit tests matched=\(matched) differing=\(differing)")
        let menuBarY = screen.frame.maxY - 12
        let menuBarPoints = stride(from: screen.frame.minX + 20, to: screen.frame.maxX, by: 40).map { NSPoint(x: $0, y: menuBarY) }
        let menuBarOwners = Set(menuBarPoints.compactMap(ownerFirstProcess(at:)))
        let systemWideMenuBarProcesses = Set(menuBarPoints.compactMap { point -> pid_t? in
            var element: AXUIElement?
            var pid: pid_t = 0
            let position = displayPoint(point)
            guard AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(position.x), Float(position.y), &element) == .success,
                  let element, AXUIElementGetPid(element, &pid) == .success
            else {
                return nil
            }
            return pid
        })
        report("menu bar: window owners=\(menuBarOwners.sorted()) system-wide element processes=\(systemWideMenuBarProcesses.sorted())")
    default:
        report("modes: windows, in-process, compare")
    }
}

@main
struct ProbeCursorWindow {
    @MainActor
    static func main() {
        let mode = CommandLine.arguments.dropFirst().first ?? "windows"
        NSApplication.shared.setActivationPolicy(.accessory)
        guard let visible = NSScreen.main?.visibleFrame else {
            report("no screen")
            return
        }
        let windowFrame = NSRect(x: visible.minX + 40, y: visible.minY + 40, width: 240, height: 160)
        let window = NSWindow(contentRect: windowFrame, styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = ThreadReportingView(frame: NSRect(origin: .zero, size: windowFrame.size))
        window.level = .floating
        window.isReleasedWhenClosed = false
        window.orderFrontRegardless()
        let overlayFrame = NSRect(x: windowFrame.midX, y: windowFrame.minY + 20, width: 300, height: 80)
        let overlay = NSPanel(contentRect: overlayFrame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        overlay.backgroundColor = NSColor.red.withAlphaComponent(0.2)
        overlay.isOpaque = false
        overlay.ignoresMouseEvents = true
        overlay.level = .statusBar
        overlay.isReleasedWhenClosed = false
        overlay.orderFrontRegardless()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            await run(mode: mode, window: window, overlay: overlay)
            window.orderOut(nil)
            overlay.orderOut(nil)
            exit(0)
        }
        NSApplication.shared.run()
    }
}
