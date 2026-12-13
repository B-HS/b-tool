import AppKit
import ApplicationServices

@MainActor
final class CursorApplicationLocator: CursorApplicationLocating {
    private static let queueLabel = "com.bhs.fourgesture.cursor-application"
    private static let finderBundleIdentifier = "com.apple.finder"
    private nonisolated static let messagingTimeout: Float = 1

    private let ownProcessIdentifier: pid_t
    private let cursorLocation: @MainActor () -> CGPoint?
    private let windowOwner: @MainActor (CGPoint) -> WindowOwner?
    private let elementRole: @Sendable (CGPoint, pid_t) -> String?
    private let queue = DispatchQueue(label: queueLabel, qos: .userInitiated)
    private var isLocating = false

    init(
        ownProcessIdentifier: pid_t = ProcessInfo.processInfo.processIdentifier,
        cursorLocation: @escaping @MainActor () -> CGPoint? = { CGEvent(source: nil)?.location },
        windowOwner: @escaping @MainActor (CGPoint) -> WindowOwner? = WindowOwner.ofWindowReceivingClicks(at:),
        elementRole: @escaping @Sendable (CGPoint, pid_t) -> String? = CursorApplicationLocator.accessibilityRole(at:inApplication:)
    ) {
        self.ownProcessIdentifier = ownProcessIdentifier
        self.cursorLocation = cursorLocation
        self.windowOwner = windowOwner
        self.elementRole = elementRole
    }

    func locate() async -> CursorApplication? {
        guard !isLocating else {
            return nil
        }
        guard let location = cursorLocation(), let owner = windowOwner(location) else {
            return .unknown
        }
        guard owner.processIdentifier != ownProcessIdentifier else {
            return nil
        }
        guard owner.bundleIdentifier == Self.finderBundleIdentifier else {
            return CursorApplication(bundleIdentifier: owner.bundleIdentifier, isOverFinderScrollArea: false)
        }
        isLocating = true
        let role = await role(at: location, inApplication: owner.processIdentifier)
        isLocating = false
        return CursorApplication(bundleIdentifier: owner.bundleIdentifier, isOverFinderScrollArea: role == kAXScrollAreaRole)
    }

    private func role(at location: CGPoint, inApplication processIdentifier: pid_t) async -> String? {
        await withCheckedContinuation { continuation in
            queue.async { [elementRole] in
                continuation.resume(returning: elementRole(location, processIdentifier))
            }
        }
    }

    private nonisolated static func accessibilityRole(at location: CGPoint, inApplication processIdentifier: pid_t) -> String? {
        let application = AXUIElementCreateApplication(processIdentifier)
        AXUIElementSetMessagingTimeout(application, messagingTimeout)
        var hitElement: AXUIElement?
        guard AXUIElementCopyElementAtPosition(application, Float(location.x), Float(location.y), &hitElement) == .success,
              let hitElement
        else {
            return nil
        }
        AXUIElementSetMessagingTimeout(hitElement, messagingTimeout)
        var role: CFTypeRef?
        guard AXUIElementCopyAttributeValue(hitElement, kAXRoleAttribute as CFString, &role) == .success else {
            return nil
        }
        return role as? String
    }
}
