import Foundation
import GestureCore
import OSLog
import Synchronization

enum CoreLogSeverity: Int, Sendable {
    case error
    case notice
    case info
    case debug

    fileprivate var osLogType: OSLogType {
        switch self {
        case .error:
            .error
        case .notice:
            .default
        case .info:
            .info
        case .debug:
            .debug
        }
    }
}

final class CoreLogFilter: Sendable {
    static let shared = CoreLogFilter()

    private let mostVerboseSeverity = Atomic<Int>(CoreLogFilter.mostVerboseSeverity(for: .standard).rawValue)

    func apply(_ level: LogLevel) {
        mostVerboseSeverity.store(Self.mostVerboseSeverity(for: level).rawValue, ordering: .relaxed)
    }

    func allows(_ severity: CoreLogSeverity) -> Bool {
        severity.rawValue <= mostVerboseSeverity.load(ordering: .relaxed)
    }

    private static func mostVerboseSeverity(for level: LogLevel) -> CoreLogSeverity {
        switch level {
        case .quiet:
            .error
        case .standard:
            .notice
        case .info:
            .info
        case .debug:
            .debug
        }
    }
}

extension Logger {
    private static let coreSubsystem = "com.bhs.fourgesture"

    static let coreMultitouch = Logger(subsystem: coreSubsystem, category: "multitouch")
    static let coreRuntime = Logger(subsystem: coreSubsystem, category: "runtime")
    static let coreSettings = Logger(subsystem: coreSubsystem, category: "settings")
    static let coreEventTap = Logger(subsystem: coreSubsystem, category: "event-tap")
    static let coreActions = Logger(subsystem: coreSubsystem, category: "actions")
    static let coreWindows = Logger(subsystem: coreSubsystem, category: "windows")

    func coreLog(_ severity: CoreLogSeverity, _ message: String) {
        guard CoreLogFilter.shared.allows(severity) else {
            return
        }
        log(level: severity.osLogType, "\(message, privacy: .public)")
    }
}
