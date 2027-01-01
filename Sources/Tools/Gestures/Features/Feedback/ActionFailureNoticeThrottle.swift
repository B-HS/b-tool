import Foundation

struct ActionFailureNoticeThrottle {
    static let repeatInterval: TimeInterval = 10

    private var lastMessage: String?
    private var lastPresentedAt: TimeInterval?

    mutating func shouldPresent(_ message: String, at time: TimeInterval) -> Bool {
        if message == lastMessage, let lastPresentedAt, time - lastPresentedAt < Self.repeatInterval {
            return false
        }
        lastMessage = message
        lastPresentedAt = time
        return true
    }
}
