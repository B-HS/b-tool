import AppKit
import ApplicationServices
import Synchronization

final class CursorApplicationLocator: Sendable {
    private static let queueLabel = "com.bhs.fourgesture.cursor-application"
    private static let finderBundleIdentifier = "com.apple.finder"

    private let queue = DispatchQueue(label: queueLabel, qos: .userInitiated)
    private let isLocating = Atomic<Bool>(false)

    func locate() async -> CursorApplication? {
        guard isLocating.compareExchange(expected: false, desired: true, ordering: .acquiring).exchanged else {
            return nil
        }
        return await withCheckedContinuation { continuation in
            queue.async {
                let cursorApplication = Self.lookUpCursorApplication()
                self.isLocating.store(false, ordering: .releasing)
                continuation.resume(returning: cursorApplication)
            }
        }
    }

    private static func lookUpCursorApplication() -> CursorApplication? {
        guard let location = CGEvent(source: nil)?.location else {
            return .unknown
        }
        var hitElement: AXUIElement?
        let hitResult = AXUIElementCopyElementAtPosition(
            AXUIElementCreateSystemWide(),
            Float(location.x),
            Float(location.y),
            &hitElement
        )
        var processIdentifier: pid_t = 0
        guard hitResult == .success, let hitElement, AXUIElementGetPid(hitElement, &processIdentifier) == .success else {
            return .unknown
        }
        guard processIdentifier != ProcessInfo.processInfo.processIdentifier else {
            return nil
        }
        let bundleIdentifier = NSRunningApplication(processIdentifier: processIdentifier)?.bundleIdentifier
        return CursorApplication(
            bundleIdentifier: bundleIdentifier,
            isOverFinderScrollArea: bundleIdentifier == finderBundleIdentifier && role(of: hitElement) == kAXScrollAreaRole
        )
    }

    private static func role(of element: AXUIElement) -> String? {
        var role: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role) == .success else {
            return nil
        }
        return role as? String
    }
}

extension CursorApplicationLocator: CursorApplicationLocating {}
