import CoreGraphics
import Foundation
import GestureCore
import OSLog
import Synchronization

private struct EventTapResources {
    let installation: Int
    let port: CFMachPort
    let source: CFRunLoopSource
    var runLoop: CFRunLoop?
}

final class EventTap: Sendable {
    private static let threadName = "com.bhs.fourgesture.event-tap"
    private static let eventsOfInterest: CGEventMask = [
        CGEventType.leftMouseDown, .leftMouseUp, .leftMouseDragged,
        .rightMouseDown, .rightMouseUp, .rightMouseDragged,
        .scrollWheel,
    ].reduce(0) { mask, type in
        mask | CGEventMask(1) << type.rawValue
    }

    private static let callback: CGEventTapCallBack = { _, type, event, context in
        guard let context else {
            return Unmanaged.passUnretained(event)
        }
        return Unmanaged<EventTap>.fromOpaque(context).takeUnretainedValue()
            .handle(type, event)
            .map(Unmanaged.passUnretained)
    }

    private let pipeline: TouchPipeline
    private let router = Mutex(ClickRouter())
    private let resources = Mutex<EventTapResources?>(nil)
    private let installationCount = Atomic<Int>(0)

    init(pipeline: TouchPipeline) {
        self.pipeline = pipeline
    }

    var isEventTapActive: Bool {
        resources.withLock { $0 != nil }
    }

    func installEventTap() {
        let installation = installationCount.wrappingAdd(1, ordering: .relaxed).newValue
        let isCreated = resources.withLock { resources -> Bool in
            guard resources == nil,
                  let port = CGEvent.tapCreate(
                      tap: .cgSessionEventTap,
                      place: .headInsertEventTap,
                      options: .defaultTap,
                      eventsOfInterest: Self.eventsOfInterest,
                      callback: Self.callback,
                      userInfo: Unmanaged.passUnretained(self).toOpaque()
                  ),
                  let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, port, 0)
            else {
                return false
            }
            CGEvent.tapEnable(tap: port, enable: false)
            resources = EventTapResources(installation: installation, port: port, source: source)
            return true
        }
        guard isCreated else {
            Logger.coreEventTap.coreLog(.error, "event tap could not be created")
            return
        }
        router.withLock { $0.reset() }
        let thread = Thread { [self] in
            runLoop(for: installation)
        }
        thread.name = Self.threadName
        thread.qualityOfService = .userInteractive
        thread.start()
        Logger.coreEventTap.coreLog(.notice, "event tap installed")
    }

    func removeEventTap() {
        let wasInstalled = resources.withLock { resources -> Bool in
            guard let installed = resources else {
                return false
            }
            CGEvent.tapEnable(tap: installed.port, enable: false)
            CFMachPortInvalidate(installed.port)
            if let runLoop = installed.runLoop {
                CFRunLoopStop(runLoop)
            }
            resources = nil
            return true
        }
        router.withLock { $0.reset() }
        if wasInstalled {
            Logger.coreEventTap.coreLog(.notice, "event tap removed")
        }
    }

    func handle(_ type: CGEventType, _ event: CGEvent) -> CGEvent? {
        let timestamp = ProcessInfo.processInfo.systemUptime
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            reenable(after: type)
            return event
        }
        guard !SyntheticInputPoster.isPosted(event) else {
            return event
        }
        if type == .scrollWheel {
            return isScrollSuppressed(event, at: timestamp) ? nil : event
        }
        guard let (button, transition) = Self.buttonTransition(for: type) else {
            return event
        }
        return Self.apply(route(transition, of: button, at: timestamp), to: event)
    }

    private func runLoop(for installation: Int) {
        let shouldRun = resources.withLock { resources -> Bool in
            guard let installed = resources, installed.installation == installation else {
                return false
            }
            let runLoop = CFRunLoopGetCurrent()
            CFRunLoopAddSource(runLoop, installed.source, .commonModes)
            resources?.runLoop = runLoop
            CGEvent.tapEnable(tap: installed.port, enable: true)
            return true
        }
        if shouldRun {
            CFRunLoopRun()
        }
    }

    private func reenable(after type: CGEventType) {
        router.withLock { $0.reset() }
        resources.withLock { resources in
            guard let port = resources?.port else {
                return
            }
            CGEvent.tapEnable(tap: port, enable: true)
        }
        let reason = type == .tapDisabledByTimeout ? "timeout" : "user input"
        Logger.coreEventTap.coreLog(.notice, "event tap re-enabled after \(reason)")
    }

    private func route(_ transition: ButtonTransition, of button: MouseButton, at timestamp: TimeInterval) -> ClickRoute {
        let click = PhysicalClick(button: button, timestamp: timestamp)
        switch transition {
        case .down:
            let decision = pipeline.buttonDown(click)
            return router.withLock { $0.buttonDown(button, decision: decision) }
        case .dragged:
            return router.withLock { $0.buttonDragged(button) }
        case .up:
            pipeline.buttonUp(click)
            return router.withLock { $0.buttonUp(button) }
        }
    }

    private func isScrollSuppressed(_ event: CGEvent, at timestamp: TimeInterval) -> Bool {
        if router.withLock({ $0.isConvertingToMiddleClick }) {
            return true
        }
        let sample = ScrollSample(
            timestamp: timestamp,
            verticalDelta: Self.scrollDelta(of: event, point: .scrollWheelEventPointDeltaAxis1, fixed: .scrollWheelEventFixedPtDeltaAxis1),
            horizontalDelta: Self.scrollDelta(of: event, point: .scrollWheelEventPointDeltaAxis2, fixed: .scrollWheelEventFixedPtDeltaAxis2),
            isContinuous: event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0
        )
        return pipeline.assessScroll(sample) == .suppress
    }

    private static func scrollDelta(of event: CGEvent, point: CGEventField, fixed: CGEventField) -> Double {
        let pointDelta = event.getIntegerValueField(point)
        return pointDelta != 0 ? Double(pointDelta) : event.getDoubleValueField(fixed)
    }

    private static func buttonTransition(for type: CGEventType) -> (MouseButton, ButtonTransition)? {
        switch type {
        case .leftMouseDown:
            (.left, .down)
        case .leftMouseDragged:
            (.left, .dragged)
        case .leftMouseUp:
            (.left, .up)
        case .rightMouseDown:
            (.right, .down)
        case .rightMouseDragged:
            (.right, .dragged)
        case .rightMouseUp:
            (.right, .up)
        default:
            nil
        }
    }

    private static func apply(_ route: ClickRoute, to event: CGEvent) -> CGEvent? {
        switch route {
        case .pass:
            return event
        case .drop:
            return nil
        case .rewrite(let rewrite):
            event.type = rewrite.button.eventType(for: rewrite.transition)
            event.setIntegerValueField(.mouseEventButtonNumber, value: Int64(rewrite.button.cgButton.rawValue))
            if rewrite.addsCommand {
                event.flags.insert(.maskCommand)
            }
            return event
        }
    }
}

extension EventTap: EventTapControlling {}

extension MouseButton {
    func eventType(for transition: ButtonTransition) -> CGEventType {
        switch (self, transition) {
        case (.left, .down):
            .leftMouseDown
        case (.left, .dragged):
            .leftMouseDragged
        case (.left, .up):
            .leftMouseUp
        case (.right, .down):
            .rightMouseDown
        case (.right, .dragged):
            .rightMouseDragged
        case (.right, .up):
            .rightMouseUp
        case (.other, .down):
            .otherMouseDown
        case (.other, .dragged):
            .otherMouseDragged
        case (.other, .up):
            .otherMouseUp
        }
    }

    var cgButton: CGMouseButton {
        switch self {
        case .left:
            .left
        case .right:
            .right
        case .other:
            .center
        }
    }
}
