import GestureCore

struct TouchActivity: Equatable {
    private(set) var hasReceivedFrames = false
    private var fingerCountsByDevice: [TouchDeviceID: Int] = [:]

    var fingerCount: Int {
        fingerCountsByDevice.values.reduce(0, +)
    }

    mutating func record(_ frame: TouchFrame) {
        hasReceivedFrames = true
        fingerCountsByDevice[frame.deviceID] = frame.contacts.filter(\.phase.isInContact).count
    }
}
