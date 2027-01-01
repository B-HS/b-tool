import Darwin
import Foundation
import IOKit

struct MultitouchFrameworkUnavailable: Error {
    let missingSymbols: [String]
}

struct MultitouchFramework {
    typealias DeviceRef = UnsafeMutableRawPointer
    typealias ContactFrameCallback = @convention(c) (
        DeviceRef?, UnsafeMutableRawPointer?, Int32, Double, Int32, UnsafeMutableRawPointer?
    ) -> Void
    typealias CreateList = @convention(c) () -> Unmanaged<CFMutableArray>?
    typealias RegisterCallback = @convention(c) (DeviceRef?, ContactFrameCallback?, UnsafeMutableRawPointer?) -> Bool
    typealias UnregisterCallback = @convention(c) (DeviceRef?, ContactFrameCallback?) -> Bool
    typealias StartDevice = @convention(c) (DeviceRef?, Int32) -> Int32
    typealias StopDevice = @convention(c) (DeviceRef?) -> Int32
    typealias BoolQuery = @convention(c) (DeviceRef?) -> Bool
    typealias UInt64Query = @convention(c) (DeviceRef?, UnsafeMutablePointer<UInt64>?) -> Int32
    typealias Int32PairQuery = @convention(c) (DeviceRef?, UnsafeMutablePointer<Int32>?, UnsafeMutablePointer<Int32>?) -> Int32
    typealias ServiceQuery = @convention(c) (DeviceRef?) -> io_service_t

    private enum Symbol {
        static let createList = "MTDeviceCreateList"
        static let registerCallback = "MTRegisterContactFrameCallbackWithRefcon"
        static let unregisterCallback = "MTUnregisterContactFrameCallback"
        static let startDevice = "MTDeviceStart"
        static let stopDevice = "MTDeviceStop"
        static let isBuiltIn = "MTDeviceIsBuiltIn"
        static let deviceID = "MTDeviceGetDeviceID"
        static let surfaceDimensions = "MTDeviceGetSensorSurfaceDimensions"
        static let service = "MTDeviceGetService"
    }

    private static let libraryPath = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
    private static let requiredSymbols = [
        Symbol.createList,
        Symbol.registerCallback,
        Symbol.unregisterCallback,
        Symbol.startDevice,
        Symbol.stopDevice,
        Symbol.isBuiltIn,
        Symbol.deviceID,
        Symbol.surfaceDimensions,
    ]

    let createList: CreateList
    let registerCallback: RegisterCallback
    let unregisterCallback: UnregisterCallback
    let startDevice: StartDevice
    let stopDevice: StopDevice
    let isBuiltIn: BoolQuery
    let deviceID: UInt64Query
    let surfaceDimensions: Int32PairQuery
    let service: ServiceQuery?

    static func load() -> Result<MultitouchFramework, MultitouchFrameworkUnavailable> {
        guard let handle = dlopen(libraryPath, RTLD_LAZY) else {
            return .failure(MultitouchFrameworkUnavailable(missingSymbols: requiredSymbols))
        }
        func function<Function>(_ name: String, as type: Function.Type) -> Function? {
            dlsym(handle, name).map { unsafeBitCast($0, to: type) }
        }
        guard let createList = function(Symbol.createList, as: CreateList.self),
              let registerCallback = function(Symbol.registerCallback, as: RegisterCallback.self),
              let unregisterCallback = function(Symbol.unregisterCallback, as: UnregisterCallback.self),
              let startDevice = function(Symbol.startDevice, as: StartDevice.self),
              let stopDevice = function(Symbol.stopDevice, as: StopDevice.self),
              let isBuiltIn = function(Symbol.isBuiltIn, as: BoolQuery.self),
              let deviceID = function(Symbol.deviceID, as: UInt64Query.self),
              let surfaceDimensions = function(Symbol.surfaceDimensions, as: Int32PairQuery.self)
        else {
            return .failure(MultitouchFrameworkUnavailable(missingSymbols: requiredSymbols.filter { dlsym(handle, $0) == nil }))
        }
        return .success(MultitouchFramework(
            createList: createList,
            registerCallback: registerCallback,
            unregisterCallback: unregisterCallback,
            startDevice: startDevice,
            stopDevice: stopDevice,
            isBuiltIn: isBuiltIn,
            deviceID: deviceID,
            surfaceDimensions: surfaceDimensions,
            service: function(Symbol.service, as: ServiceQuery.self)
        ))
    }
}
