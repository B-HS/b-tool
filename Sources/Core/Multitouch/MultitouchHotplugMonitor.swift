import Foundation
import IOKit
import OSLog
import Synchronization

final class MultitouchHotplugMonitor: Sendable {
    private static let serviceClassName = "AppleMultitouchDevice"
    private static let queueLabel = "com.bhs.fourgesture.multitouch-hotplug"
    private static let notificationTypes = [kIOFirstMatchNotification, kIOTerminatedNotification]

    private static let matchingCallback: IOServiceMatchingCallback = { context, iterator in
        drain(iterator)
        guard let context else {
            return
        }
        Unmanaged<MultitouchHotplugMonitor>.fromOpaque(context).takeUnretainedValue().onChange()
    }

    private let queue = DispatchQueue(label: queueLabel)
    private let onChange: @Sendable () -> Void
    private let notificationPort = Mutex<IONotificationPortRef?>(nil)

    init(onChange: @escaping @Sendable () -> Void) {
        self.onChange = onChange
    }

    func start() {
        notificationPort.withLock { notificationPort in
            guard notificationPort == nil, let port = IONotificationPortCreate(kIOMainPortDefault) else {
                return
            }
            IONotificationPortSetDispatchQueue(port, queue)
            let context = Unmanaged.passRetained(self).toOpaque()
            for notificationType in Self.notificationTypes {
                var iterator: io_iterator_t = 0
                let result = IOServiceAddMatchingNotification(
                    port,
                    notificationType,
                    IOServiceMatching(Self.serviceClassName),
                    Self.matchingCallback,
                    context,
                    &iterator
                )
                guard result == KERN_SUCCESS else {
                    Logger.coreMultitouch.coreLog(.error, "hotplug notification registration failed result=\(result)")
                    continue
                }
                Self.drain(iterator)
            }
            notificationPort = port
        }
    }

    private static func drain(_ iterator: io_iterator_t) {
        while case let service = IOIteratorNext(iterator), service != 0 {
            IOObjectRelease(service)
        }
    }
}
