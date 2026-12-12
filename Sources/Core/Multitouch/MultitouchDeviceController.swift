import Foundation
import GestureCore
import IOKit
import OSLog

struct MultitouchDeviceInventory: Equatable, Sendable {
    static let empty = MultitouchDeviceInventory(trackpads: [], otherDeviceCount: 0)

    let trackpads: [TrackpadDevice]
    let otherDeviceCount: Int
}

@MainActor
final class MultitouchDeviceController {
    private static let threadedStartMode: Int32 = 0
    private static let successStatus: Int32 = 0
    private static let surfaceUnitsPerMillimeter = 100.0
    private static let deviceUsagePairsKey = "DeviceUsagePairs"
    private static let usagePageKey = "DeviceUsagePage"
    private static let usageKey = "DeviceUsage"
    private static let digitizerUsagePage = 13
    private static let touchPadUsage = 5

    private let framework: MultitouchFramework
    private let bridge: MultitouchBridge
    private let callbackContext: UnsafeMutableRawPointer
    private var deviceList: CFMutableArray?
    private var runningDevices: [MultitouchFramework.DeviceRef] = []

    init(framework: MultitouchFramework, bridge: MultitouchBridge) {
        self.framework = framework
        self.bridge = bridge
        callbackContext = Unmanaged.passRetained(bridge).toOpaque()
    }

    func start() -> MultitouchDeviceInventory {
        stop()
        guard let list = framework.createList()?.takeRetainedValue() else {
            Logger.coreMultitouch.coreLog(.error, "MTDeviceCreateList returned no list")
            return .empty
        }
        deviceList = list
        let devices = (0..<CFArrayGetCount(list)).compactMap { index in
            CFArrayGetValueAtIndex(list, index).map { UnsafeMutableRawPointer(mutating: $0) }
        }
        let trackpadDevices = devices.filter(isTrackpad)
        let trackpads = trackpadDevices.compactMap(startTrackpad)
        Logger.coreMultitouch.coreLog(
            .notice,
            "multitouch devices=\(devices.count) trackpads=\(trackpadDevices.count) running=\(trackpads.count)"
        )
        return MultitouchDeviceInventory(trackpads: trackpads, otherDeviceCount: devices.count - trackpadDevices.count)
    }

    func stop() {
        for device in runningDevices {
            _ = framework.unregisterCallback(device, MultitouchBridge.contactFrameCallback)
            _ = framework.stopDevice(device)
        }
        runningDevices = []
        bridge.unregisterAllDevices()
        deviceList = nil
    }

    private func startTrackpad(_ device: MultitouchFramework.DeviceRef) -> TrackpadDevice? {
        var rawDeviceID: UInt64 = 0
        guard framework.deviceID(device, &rawDeviceID) == Self.successStatus else {
            Logger.coreMultitouch.coreLog(.error, "MTDeviceGetDeviceID failed")
            return nil
        }
        let trackpad = TrackpadDevice(
            id: TouchDeviceID(rawValue: rawDeviceID),
            isBuiltIn: framework.isBuiltIn(device),
            surface: surface(of: device)
        )
        bridge.register(trackpad, for: device)
        guard framework.registerCallback(device, MultitouchBridge.contactFrameCallback, callbackContext) else {
            bridge.unregister(device)
            Logger.coreMultitouch.coreLog(.error, "contact frame callback slots are full")
            return nil
        }
        let startStatus = framework.startDevice(device, Self.threadedStartMode)
        guard startStatus == Self.successStatus else {
            _ = framework.unregisterCallback(device, MultitouchBridge.contactFrameCallback)
            bridge.unregister(device)
            Logger.coreMultitouch.coreLog(.error, "MTDeviceStart failed status=\(startStatus)")
            return nil
        }
        runningDevices.append(device)
        return trackpad
    }

    private func surface(of device: MultitouchFramework.DeviceRef) -> TouchSurface? {
        var width: Int32 = 0
        var height: Int32 = 0
        guard framework.surfaceDimensions(device, &width, &height) == Self.successStatus, width > 0, height > 0 else {
            return nil
        }
        return TouchSurface(
            widthMillimeters: Double(width) / Self.surfaceUnitsPerMillimeter,
            heightMillimeters: Double(height) / Self.surfaceUnitsPerMillimeter
        )
    }

    private func isTrackpad(_ device: MultitouchFramework.DeviceRef) -> Bool {
        guard let service = framework.service?(device), service != 0,
              let usagePairs = IORegistryEntrySearchCFProperty(
                  service,
                  kIOServicePlane,
                  Self.deviceUsagePairsKey as CFString,
                  kCFAllocatorDefault,
                  IOOptionBits(kIORegistryIterateRecursively | kIORegistryIterateParents)
              ) as? [[String: Any]]
        else {
            return true
        }
        return usagePairs.contains { pair in
            pair[Self.usagePageKey] as? Int == Self.digitizerUsagePage && pair[Self.usageKey] as? Int == Self.touchPadUsage
        }
    }
}
