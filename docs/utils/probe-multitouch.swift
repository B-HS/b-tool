import ApplicationServices
import CoreFoundation
import CoreGraphics
import Darwin
import Foundation
import IOKit
import IOKit.hid
import Synchronization

let MULTITOUCH_FRAMEWORK_PATH = "/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport"
let APPLICATION_SERVICES_PATH = "/System/Library/Frameworks/ApplicationServices.framework/ApplicationServices"
let SKYLIGHT_PATH = "/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight"
let MEDIA_REMOTE_PATH = "/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote"
let DEFAULT_CAPTURE_SECONDS = 5.0
let FLAG_PREFIX = "--"
let PERMISSIONS_FLAG = "--permissions"
let RUN_LOOP_IDLE_SLEEP_SECONDS = 0.05
let TOUCH_RECORD_STRIDE = 96
let DEVICE_START_MODE: Int32 = 0
let MAX_DECODED_TOUCHES = 5
let THREAD_NAME_BUFFER_SIZE = 64
let IO_CLASS_NAME_BUFFER_SIZE = 128

let REQUIRED_MULTITOUCH_SYMBOLS = [
    "MTDeviceCreateList",
    "MTRegisterContactFrameCallbackWithRefcon",
    "MTUnregisterContactFrameCallback",
    "MTDeviceStart",
    "MTDeviceStop",
    "MTDeviceIsRunning",
    "MTDeviceIsBuiltIn",
    "MTDeviceGetDeviceID",
    "MTDeviceGetSensorSurfaceDimensions",
]

let OPTIONAL_MULTITOUCH_SYMBOLS = [
    "MTDeviceCreateDefault",
    "MTDeviceIsAvailable",
    "MTDeviceRelease",
    "MTRegisterContactFrameCallback",
    "MTUnregisterContactFrameCallbackWithRefcon",
    "MTDeviceGetSensorDimensions",
    "MTDeviceGetFamilyID",
    "MTDeviceGetDriverType",
    "MTDeviceIsOpaqueSurface",
    "MTDeviceGetService",
    "MTDeviceGetTransportMethod",
    "MTDeviceSupportsForce",
    "MTDeviceSupportsActuation",
    "MTDeviceIsMTHIDDevice",
    "MTDeviceIsAlive",
    "MTDeviceGetGUID",
    "MTDeviceCreateFromDeviceID",
    "MTDeviceScheduleOnRunLoop",
    "MTDeviceCreateMultitouchDispatchSource",
    "MTRegisterPathCallback",
    "MTUnregisterPathCallback",
    "MTActuatorCreateFromDeviceID",
    "MTActuatorActuate",
]

let PRIVATE_HELPER_SYMBOLS: [(path: String, symbol: String)] = [
    (APPLICATION_SERVICES_PATH, "CoreDockSendNotification"),
    (APPLICATION_SERVICES_PATH, "_AXUIElementGetWindow"),
    (SKYLIGHT_PATH, "SLSMainConnectionID"),
    (SKYLIGHT_PATH, "CGSMainConnectionID"),
    (SKYLIGHT_PATH, "CGSGetSymbolicHotKeyValue"),
    (SKYLIGHT_PATH, "CGSIsSymbolicHotKeyEnabled"),
    (MEDIA_REMOTE_PATH, "MRMediaRemoteSendCommand"),
]

let TRACKPAD_PREFERENCE_DOMAINS = [
    "com.apple.AppleMultitouchTrackpad",
    "com.apple.driver.AppleBluetoothMultitouch.trackpad",
]

let TRACKPAD_PREFERENCE_KEYS = [
    "Clicking",
    "TrackpadRightClick",
    "TrackpadThreeFingerDrag",
    "TrackpadThreeFingerTapGesture",
    "TrackpadThreeFingerHorizSwipeGesture",
    "TrackpadThreeFingerVertSwipeGesture",
    "TrackpadFourFingerHorizSwipeGesture",
    "TrackpadFourFingerVertSwipeGesture",
    "TrackpadFourFingerPinchGesture",
    "TrackpadFiveFingerPinchGesture",
    "TrackpadTwoFingerFromRightEdgeSwipeGesture",
    "TrackpadTwoFingerDoubleTapGesture",
]

let GLOBAL_PREFERENCE_KEYS = [
    "com.apple.trackpad.forceClick",
    "com.apple.swipescrolldirection",
]

let IOREGISTRY_DEVICE_KEYS = [
    "Product",
    "Transport",
    "MT Built-In",
    "MTHIDDevice",
    "Family ID",
    "Multitouch ID",
    "ReportInterval",
    "Sensor Surface Width",
    "Sensor Surface Height",
]

let IOREGISTRY_PREFERENCES_KEY = "MultitouchPreferences"

enum TouchRecordOffset {
    static let frame = 0
    static let timestamp = 8
    static let pathIndex = 16
    static let state = 20
    static let fingerID = 24
    static let handID = 28
    static let normalizedPositionX = 32
    static let normalizedPositionY = 36
    static let normalizedVelocityX = 40
    static let normalizedVelocityY = 44
    static let zTotal = 48
    static let field52 = 52
    static let angle = 56
    static let majorAxis = 60
    static let minorAxis = 64
    static let absolutePositionX = 68
    static let absolutePositionY = 72
    static let absoluteVelocityX = 76
    static let absoluteVelocityY = 80
    static let field84 = 84
    static let field88 = 88
    static let zDensity = 92
}

typealias MTDeviceRef = UnsafeMutableRawPointer
typealias MTContactFrameCallback = @convention(c) (MTDeviceRef?, UnsafeMutableRawPointer?, Int32, Double, Int32, UnsafeMutableRawPointer?) -> Void
typealias MTDeviceCreateListFunction = @convention(c) () -> Unmanaged<CFMutableArray>?
typealias MTDeviceBoolQuery = @convention(c) (MTDeviceRef?) -> Bool
typealias MTDeviceInt32Query = @convention(c) (MTDeviceRef?, UnsafeMutablePointer<Int32>?) -> Int32
typealias MTDeviceInt32PairQuery = @convention(c) (MTDeviceRef?, UnsafeMutablePointer<Int32>?, UnsafeMutablePointer<Int32>?) -> Int32
typealias MTDeviceUInt64Query = @convention(c) (MTDeviceRef?, UnsafeMutablePointer<UInt64>?) -> Int32
typealias MTDeviceServiceQuery = @convention(c) (MTDeviceRef?) -> io_service_t
typealias MTRegisterContactFrameCallbackWithRefconFunction = @convention(c) (MTDeviceRef?, MTContactFrameCallback?, UnsafeMutableRawPointer?) -> Bool
typealias MTUnregisterContactFrameCallbackFunction = @convention(c) (MTDeviceRef?, MTContactFrameCallback?) -> Bool
typealias MTDeviceStartFunction = @convention(c) (MTDeviceRef?, Int32) -> Int32
typealias MTDeviceStopFunction = @convention(c) (MTDeviceRef?) -> Int32

struct DecodedTouch: Sendable {
    let frame: Int32
    let timestamp: Double
    let pathIndex: Int32
    let state: Int32
    let fingerID: Int32
    let handID: Int32
    let normalizedPosition: (Float, Float)
    let normalizedVelocity: (Float, Float)
    let zTotal: Float
    let field52: Int32
    let angle: Float
    let majorAxis: Float
    let minorAxis: Float
    let absolutePosition: (Float, Float)
    let absoluteVelocity: (Float, Float)
    let field84: Int32
    let field88: Int32
    let zDensity: Float

    init(record: UnsafeRawPointer) {
        func float(_ offset: Int) -> Float { record.loadUnaligned(fromByteOffset: offset, as: Float.self) }
        func int32(_ offset: Int) -> Int32 { record.loadUnaligned(fromByteOffset: offset, as: Int32.self) }
        frame = int32(TouchRecordOffset.frame)
        timestamp = record.loadUnaligned(fromByteOffset: TouchRecordOffset.timestamp, as: Double.self)
        pathIndex = int32(TouchRecordOffset.pathIndex)
        state = int32(TouchRecordOffset.state)
        fingerID = int32(TouchRecordOffset.fingerID)
        handID = int32(TouchRecordOffset.handID)
        normalizedPosition = (float(TouchRecordOffset.normalizedPositionX), float(TouchRecordOffset.normalizedPositionY))
        normalizedVelocity = (float(TouchRecordOffset.normalizedVelocityX), float(TouchRecordOffset.normalizedVelocityY))
        zTotal = float(TouchRecordOffset.zTotal)
        field52 = int32(TouchRecordOffset.field52)
        angle = float(TouchRecordOffset.angle)
        majorAxis = float(TouchRecordOffset.majorAxis)
        minorAxis = float(TouchRecordOffset.minorAxis)
        absolutePosition = (float(TouchRecordOffset.absolutePositionX), float(TouchRecordOffset.absolutePositionY))
        absoluteVelocity = (float(TouchRecordOffset.absoluteVelocityX), float(TouchRecordOffset.absoluteVelocityY))
        field84 = int32(TouchRecordOffset.field84)
        field88 = int32(TouchRecordOffset.field88)
        zDensity = float(TouchRecordOffset.zDensity)
    }

    var summary: String {
        "frame=\(frame) ts=\(timestamp) path=\(pathIndex) state=\(state) finger=\(fingerID) hand=\(handID) "
            + "norm=(\(normalizedPosition.0), \(normalizedPosition.1)) normVel=(\(normalizedVelocity.0), \(normalizedVelocity.1)) "
            + "zTotal=\(zTotal) f52=\(field52) angle=\(angle) major=\(majorAxis) minor=\(minorAxis) "
            + "abs=(\(absolutePosition.0), \(absolutePosition.1)) absVel=(\(absoluteVelocity.0), \(absoluteVelocity.1)) "
            + "f84=\(field84) f88=\(field88) zDensity=\(zDensity)"
    }
}

struct FrameSnapshot: Sendable {
    let frameArgument: Int32
    let timestampArgument: Double
    let touchCount: Int
    let isMainThread: Bool
    let threadName: String
    let qualityOfService: UInt32
    let firstRecordBytes: [UInt8]
    let touches: [DecodedTouch]
}

struct CaptureState: Sendable {
    var frameCount = 0
    var nonEmptyFrameCount = 0
    var maxTouchCount = 0
    var observedStates: Set<Int32> = []
    var firstTimestamp: Double?
    var lastTimestamp: Double?
    var lastFrameArgument: Int32?
    var nonSequentialFrameCount = 0
    var frameFieldMismatchCount = 0
    var firstFrame: FrameSnapshot?
    var firstNonEmptyFrame: FrameSnapshot?
}

final class FrameCollector: Sendable {
    let deviceIndex: Int
    let state = Mutex(CaptureState())

    init(deviceIndex: Int) {
        self.deviceIndex = deviceIndex
    }

    func record(touches: UnsafeMutableRawPointer?, count: Int, timestamp: Double, frame: Int32) {
        let decoded = (0..<min(count, MAX_DECODED_TOUCHES)).compactMap { index in
            touches.map { DecodedTouch(record: UnsafeRawPointer($0 + index * TOUCH_RECORD_STRIDE)) }
        }
        let mismatch = decoded.contains { $0.frame != frame || $0.timestamp != timestamp }
        state.withLock { state in
            state.frameCount += 1
            state.maxTouchCount = max(state.maxTouchCount, count)
            state.observedStates.formUnion(decoded.map(\.state))
            state.firstTimestamp = state.firstTimestamp ?? timestamp
            state.lastTimestamp = timestamp
            if let last = state.lastFrameArgument, frame != last + 1 {
                state.nonSequentialFrameCount += 1
            }
            state.lastFrameArgument = frame
            if mismatch {
                state.frameFieldMismatchCount += 1
            }
            if count > 0 {
                state.nonEmptyFrameCount += 1
            }
            if state.firstFrame == nil {
                state.firstFrame = makeSnapshot(touches: touches, count: count, timestamp: timestamp, frame: frame, decoded: decoded)
            }
            if count > 0, state.firstNonEmptyFrame == nil {
                state.firstNonEmptyFrame = makeSnapshot(touches: touches, count: count, timestamp: timestamp, frame: frame, decoded: decoded)
            }
        }
    }

    private func makeSnapshot(touches: UnsafeMutableRawPointer?, count: Int, timestamp: Double, frame: Int32, decoded: [DecodedTouch]) -> FrameSnapshot {
        let bytes = count > 0 ? touches.map { Array(UnsafeRawBufferPointer(start: $0, count: TOUCH_RECORD_STRIDE)) } ?? [] : []
        return FrameSnapshot(
            frameArgument: frame,
            timestampArgument: timestamp,
            touchCount: count,
            isMainThread: pthread_main_np() != 0,
            threadName: currentThreadName(),
            qualityOfService: qos_class_self().rawValue,
            firstRecordBytes: bytes,
            touches: decoded
        )
    }
}

let handleContactFrame: MTContactFrameCallback = { _, touches, count, timestamp, frame, refcon in
    guard let refcon else {
        return
    }
    Unmanaged<FrameCollector>.fromOpaque(refcon).takeUnretainedValue()
        .record(touches: touches, count: Int(count), timestamp: timestamp, frame: frame)
}

func string(fromNullTerminated buffer: [CChar]) -> String {
    String(decoding: buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
}

func currentThreadName() -> String {
    var buffer = [CChar](repeating: 0, count: THREAD_NAME_BUFFER_SIZE)
    pthread_getname_np(pthread_self(), &buffer, buffer.count)
    let name = string(fromNullTerminated: buffer)
    return name.isEmpty ? "(unnamed)" : name
}

struct SymbolTable {
    let handle: UnsafeMutableRawPointer

    func address(_ name: String) -> UnsafeMutableRawPointer? {
        dlsym(handle, name)
    }

    func function<Function>(_ name: String, as type: Function.Type) -> Function? {
        address(name).map { unsafeBitCast($0, to: type) }
    }
}

final class ReportWriter {
    private var lines: [String] = []

    func add(_ line: String) {
        lines.append(line)
        print(line)
    }

    func section(_ title: String) {
        add("")
        add("## \(title)")
    }

    func write(to path: String?) {
        guard let path else {
            return
        }
        try? (lines.joined(separator: "\n") + "\n").write(toFile: path, atomically: true, encoding: .utf8)
    }
}

func describe(_ value: CFTypeRef?) -> String {
    guard let value else {
        return "(absent)"
    }
    return String(describing: value).replacingOccurrences(of: "\n", with: " ")
}

func describeAccess(_ access: IOHIDAccessType) -> String {
    switch access {
    case kIOHIDAccessTypeGranted: "granted"
    case kIOHIDAccessTypeDenied: "denied"
    default: "unknown"
    }
}

func hexDump(_ bytes: [UInt8]) -> [String] {
    stride(from: 0, to: bytes.count, by: 16).map { start in
        let row = bytes[start..<min(start + 16, bytes.count)].map { String(format: "%02x", $0) }.joined(separator: " ")
        return String(format: "  +%02d: ", start) + row
    }
}

let report = ReportWriter()
let arguments = CommandLine.arguments
let positionalArguments = arguments.dropFirst().filter { !$0.hasPrefix(FLAG_PREFIX) }
let shouldCheckPermissions = arguments.contains(PERMISSIONS_FLAG)
let captureSeconds = positionalArguments.first.flatMap(Double.init) ?? DEFAULT_CAPTURE_SECONDS
let outputPath = positionalArguments.dropFirst().first

report.add("# probe-multitouch")
report.section("environment")
report.add("os=\(ProcessInfo.processInfo.operatingSystemVersionString)")
report.add("pid=\(getpid()) ppid=\(getppid()) executable=\(arguments[0])")
report.add("bundleIdentifier=\(Bundle.main.bundleIdentifier ?? "(none)")")
report.add("captureSeconds=\(captureSeconds)")

report.section("permission preflight")
if shouldCheckPermissions {
    report.add("AXIsProcessTrusted=\(AXIsProcessTrusted())")
    report.add("CGPreflightListenEventAccess=\(CGPreflightListenEventAccess())")
    report.add("CGPreflightPostEventAccess=\(CGPreflightPostEventAccess())")
    report.add("IOHIDCheckAccess(listenEvent)=\(describeAccess(IOHIDCheckAccess(kIOHIDRequestTypeListenEvent)))")
    report.add("IOHIDCheckAccess(postEvent)=\(describeAccess(IOHIDCheckAccess(kIOHIDRequestTypePostEvent)))")
} else {
    report.add("skipped (pass \(PERMISSIONS_FLAG) to run)")
}

report.section("trackpad preferences (read only)")
for domain in TRACKPAD_PREFERENCE_DOMAINS {
    let values = TRACKPAD_PREFERENCE_KEYS.map { key in
        "\(key)=\(describe(CFPreferencesCopyAppValue(key as CFString, domain as CFString)))"
    }
    report.add("\(domain): " + values.joined(separator: ", "))
}
let globalValues = GLOBAL_PREFERENCE_KEYS.map { key in
    "\(key)=\(describe(CFPreferencesCopyAppValue(key as CFString, kCFPreferencesAnyApplication)))"
}
report.add("global: " + globalValues.joined(separator: ", "))

report.section("private helper symbols (presence only, never called)")
for entry in PRIVATE_HELPER_SYMBOLS {
    let handle = dlopen(entry.path, RTLD_LAZY)
    let address = handle.flatMap { dlsym($0, entry.symbol) }
    report.add("\(entry.symbol) in \((entry.path as NSString).lastPathComponent): \(address == nil ? "missing" : "present")")
}

report.section("MultitouchSupport load")
guard let frameworkHandle = dlopen(MULTITOUCH_FRAMEWORK_PATH, RTLD_LAZY) else {
    report.add("dlopen failed: \(dlerror().map { String(cString: $0) } ?? "(no error)")")
    report.write(to: outputPath)
    exit(1)
}
report.add("dlopen ok")
let symbols = SymbolTable(handle: frameworkHandle)
let missingRequired = REQUIRED_MULTITOUCH_SYMBOLS.filter { symbols.address($0) == nil }
for name in REQUIRED_MULTITOUCH_SYMBOLS + OPTIONAL_MULTITOUCH_SYMBOLS {
    let kind = REQUIRED_MULTITOUCH_SYMBOLS.contains(name) ? "required" : "optional"
    report.add("\(kind) \(name): \(symbols.address(name) == nil ? "missing" : "present")")
}
guard missingRequired.isEmpty,
      let createList = symbols.function("MTDeviceCreateList", as: MTDeviceCreateListFunction.self),
      let registerCallback = symbols.function("MTRegisterContactFrameCallbackWithRefcon", as: MTRegisterContactFrameCallbackWithRefconFunction.self),
      let unregisterCallback = symbols.function("MTUnregisterContactFrameCallback", as: MTUnregisterContactFrameCallbackFunction.self),
      let startDevice = symbols.function("MTDeviceStart", as: MTDeviceStartFunction.self),
      let stopDevice = symbols.function("MTDeviceStop", as: MTDeviceStopFunction.self),
      let isRunning = symbols.function("MTDeviceIsRunning", as: MTDeviceBoolQuery.self),
      let isBuiltIn = symbols.function("MTDeviceIsBuiltIn", as: MTDeviceBoolQuery.self),
      let getDeviceID = symbols.function("MTDeviceGetDeviceID", as: MTDeviceUInt64Query.self),
      let getSurfaceDimensions = symbols.function("MTDeviceGetSensorSurfaceDimensions", as: MTDeviceInt32PairQuery.self)
else {
    report.add("missing required symbols: \(missingRequired)")
    report.write(to: outputPath)
    exit(1)
}
let getSensorDimensions = symbols.function("MTDeviceGetSensorDimensions", as: MTDeviceInt32PairQuery.self)
let getFamilyID = symbols.function("MTDeviceGetFamilyID", as: MTDeviceInt32Query.self)
let getDriverType = symbols.function("MTDeviceGetDriverType", as: MTDeviceInt32Query.self)
let getTransportMethod = symbols.function("MTDeviceGetTransportMethod", as: MTDeviceInt32Query.self)
let isOpaqueSurface = symbols.function("MTDeviceIsOpaqueSurface", as: MTDeviceBoolQuery.self)
let supportsForce = symbols.function("MTDeviceSupportsForce", as: MTDeviceBoolQuery.self)
let supportsActuation = symbols.function("MTDeviceSupportsActuation", as: MTDeviceBoolQuery.self)
let isMTHIDDevice = symbols.function("MTDeviceIsMTHIDDevice", as: MTDeviceBoolQuery.self)
let getService = symbols.function("MTDeviceGetService", as: MTDeviceServiceQuery.self)

report.section("devices")
guard let deviceList = createList()?.takeRetainedValue() else {
    report.add("MTDeviceCreateList returned NULL")
    report.write(to: outputPath)
    exit(1)
}
let devices: [MTDeviceRef] = (0..<CFArrayGetCount(deviceList)).compactMap { index in
    CFArrayGetValueAtIndex(deviceList, index).map { UnsafeMutableRawPointer(mutating: $0) }
}
report.add("deviceCount=\(devices.count)")

func int32Value(_ query: MTDeviceInt32Query?, _ device: MTDeviceRef) -> String {
    guard let query else {
        return "(no symbol)"
    }
    var value: Int32 = 0
    let status = query(device, &value)
    return status == 0 ? "\(value)" : "error \(status)"
}

func pairValue(_ query: MTDeviceInt32PairQuery?, _ device: MTDeviceRef) -> String {
    guard let query else {
        return "(no symbol)"
    }
    var first: Int32 = 0
    var second: Int32 = 0
    let status = query(device, &first, &second)
    return status == 0 ? "\(first)x\(second)" : "error \(status)"
}

func boolValue(_ query: MTDeviceBoolQuery?, _ device: MTDeviceRef) -> String {
    query.map { "\($0(device))" } ?? "(no symbol)"
}

for (index, device) in devices.enumerated() {
    var deviceID: UInt64 = 0
    let deviceIDStatus = getDeviceID(device, &deviceID)
    report.add("[\(index)] deviceID=\(deviceIDStatus == 0 ? "\(deviceID)" : "error \(deviceIDStatus)") builtIn=\(isBuiltIn(device)) running=\(isRunning(device))")
    report.add("[\(index)] surface(1/100mm)=\(pairValue(getSurfaceDimensions, device)) sensor(rows x cols)=\(pairValue(getSensorDimensions, device))")
    report.add("[\(index)] familyID=\(int32Value(getFamilyID, device)) driverType=\(int32Value(getDriverType, device)) transport=\(int32Value(getTransportMethod, device))")
    report.add("[\(index)] opaque=\(boolValue(isOpaqueSurface, device)) force=\(boolValue(supportsForce, device)) actuation=\(boolValue(supportsActuation, device)) mthid=\(boolValue(isMTHIDDevice, device))")
    guard let service = getService?(device), service != 0 else {
        report.add("[\(index)] service=(none)")
        continue
    }
    var className = [CChar](repeating: 0, count: IO_CLASS_NAME_BUFFER_SIZE)
    IOObjectGetClass(service, &className)
    var entryID: UInt64 = 0
    IORegistryEntryGetRegistryEntryID(service, &entryID)
    report.add("[\(index)] service=\(service) class=\(string(fromNullTerminated: className)) registryEntryID=\(entryID)")
    for key in IOREGISTRY_DEVICE_KEYS {
        let value = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        report.add("[\(index)] ioreg \(key)=\(describe(value))")
    }
    let preferences = IORegistryEntryCreateCFProperty(service, IOREGISTRY_PREFERENCES_KEY as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    report.add("[\(index)] ioreg \(IOREGISTRY_PREFERENCES_KEY) present=\(preferences != nil)")
}

report.section("capture")
let collectors = devices.indices.map { FrameCollector(deviceIndex: $0) }
for (index, device) in devices.enumerated() {
    let refcon = Unmanaged.passUnretained(collectors[index]).toOpaque()
    let registered = registerCallback(device, handleContactFrame, refcon)
    let startStatus = startDevice(device, DEVICE_START_MODE)
    report.add("[\(index)] register=\(registered) start=\(startStatus) runningAfterStart=\(isRunning(device))")
}
let deadline = Date().addingTimeInterval(captureSeconds)
var runLoopFinishedCount = 0
while Date() < deadline {
    let result = CFRunLoopRunInMode(.defaultMode, deadline.timeIntervalSinceNow, true)
    if result == .finished {
        runLoopFinishedCount += 1
        Thread.sleep(forTimeInterval: RUN_LOOP_IDLE_SLEEP_SECONDS)
    }
}
report.add("mainRunLoopHadNoSources=\(runLoopFinishedCount > 0)")
for (index, device) in devices.enumerated() {
    let unregistered = unregisterCallback(device, handleContactFrame)
    let stopStatus = stopDevice(device)
    report.add("[\(index)] unregister=\(unregistered) stop=\(stopStatus) runningAfterStop=\(isRunning(device))")
}

report.section("results")
for collector in collectors {
    let state = collector.state.withLock { $0 }
    let index = collector.deviceIndex
    let duration = zip(state.firstTimestamp.map { [$0] } ?? [], state.lastTimestamp.map { [$0] } ?? []).map { $1 - $0 }.first ?? 0
    let rate = duration > 0 ? Double(state.frameCount - 1) / duration : 0
    report.add("[\(index)] frames=\(state.frameCount) nonEmpty=\(state.nonEmptyFrameCount) maxTouches=\(state.maxTouchCount) states=\(state.observedStates.sorted())")
    report.add("[\(index)] timestampSpan=\(duration)s approxRate=\(String(format: "%.1f", rate))Hz nonSequentialFrames=\(state.nonSequentialFrameCount) recordFieldMismatch=\(state.frameFieldMismatchCount)")
    for (label, snapshot) in [("firstFrame", state.firstFrame), ("firstNonEmptyFrame", state.firstNonEmptyFrame)] {
        guard let snapshot else {
            report.add("[\(index)] \(label)=(none)")
            continue
        }
        report.add("[\(index)] \(label): frameArg=\(snapshot.frameArgument) timestampArg=\(snapshot.timestampArgument) touches=\(snapshot.touchCount)")
        report.add("[\(index)] \(label): callbackThread main=\(snapshot.isMainThread) name=\(snapshot.threadName) qos=0x\(String(snapshot.qualityOfService, radix: 16))")
        for touch in snapshot.touches {
            report.add("[\(index)] \(label): \(touch.summary)")
        }
        for line in hexDump(snapshot.firstRecordBytes) {
            report.add(line)
        }
    }
}
withExtendedLifetime(collectors) {}
report.write(to: outputPath)
