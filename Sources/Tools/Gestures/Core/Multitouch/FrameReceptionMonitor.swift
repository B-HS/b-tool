import AppKit

@MainActor
final class FrameReceptionMonitor {
    private static let trackpadScrollGesturesForEvidence = 3

    private var scrollMonitor: Any?
    private var trackpadScrollGestureCount = 0

    func start(onFramesMissing: @escaping @MainActor () -> Void) {
        guard scrollMonitor == nil else {
            return
        }
        trackpadScrollGestureCount = 0
        scrollMonitor = NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, event.phase == .began else {
                return
            }
            trackpadScrollGestureCount += 1
            guard trackpadScrollGestureCount >= Self.trackpadScrollGesturesForEvidence else {
                return
            }
            stop()
            onFramesMissing()
        }
    }

    func stop() {
        if let scrollMonitor {
            NSEvent.removeMonitor(scrollMonitor)
        }
        scrollMonitor = nil
    }
}
