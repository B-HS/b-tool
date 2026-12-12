import Foundation
import GestureCore
import Synchronization

final class TouchPipeline: Sendable {
    private static let deadlineLeeway = DispatchTimeInterval.milliseconds(1)
    private static let deadlineQueueLabel = "com.bhs.fourgesture.recognizer-deadline"

    static let inactiveSettings = GestureSettings(isEnabled: false)

    let outputs: AsyncStream<TouchPipelineOutput>
    private let state: Mutex<TouchPipelineState>
    private let deadlineTimer: any DispatchSourceTimer

    init(makeRecognizer: (GestureRecognizerConfiguration) -> any GestureRecognizer) {
        let (outputs, continuation) = AsyncStream.makeStream(of: TouchPipelineOutput.self)
        let settings = Self.inactiveSettings
        let applicationContext = ApplicationContext()
        let recognizer = makeRecognizer(
            GestureRecognizerConfiguration(settings: settings, applicationContext: applicationContext)
        )
        self.outputs = outputs
        state = Mutex(TouchPipelineState(
            recognizer: recognizer,
            settings: settings,
            applicationContext: applicationContext,
            continuation: continuation
        ))
        deadlineTimer = DispatchSource.makeTimerSource(
            queue: DispatchQueue(label: Self.deadlineQueueLabel, qos: .userInteractive)
        )
        deadlineTimer.setEventHandler { [weak self] in
            self?.advance(to: ProcessInfo.processInfo.systemUptime)
        }
        deadlineTimer.schedule(deadline: .distantFuture, repeating: .never, leeway: Self.deadlineLeeway)
        deadlineTimer.resume()
    }

    deinit {
        deadlineTimer.cancel()
    }

    func process(_ frame: TouchFrame) {
        let contactCount = frame.contacts.count { $0.phase.isInContact }
        state.withLock { state in
            let previousContactCount = state.totalContactCount
            state.contactCounts[frame.deviceID] = contactCount
            if previousContactCount == 0, contactCount > 0 {
                state.continuation.yield(.touchBegan)
            }
            var clampedFrame = frame
            clampedFrame.timestamp = state.clamp(frame.timestamp)
            state.emit(state.recognizer.process(clampedFrame))
            if previousContactCount > 0, state.totalContactCount == 0 {
                state.continuation.yield(.touchEnded)
            }
            scheduleDeadline(&state)
        }
    }

    func advance(to timestamp: TimeInterval) {
        state.withLock { state in
            let clampedTimestamp = state.clamp(timestamp)
            state.emit(state.recognizer.advance(to: clampedTimestamp))
            state.scheduledDeadline = nil
            scheduleDeadline(&state)
        }
    }

    func buttonDown(_ click: PhysicalClick) -> ClickDecision {
        state.withLock { state in
            var clampedClick = click
            clampedClick.timestamp = state.clamp(click.timestamp)
            let assessment = state.recognizer.buttonDown(clampedClick)
            state.emit(assessment.events)
            let decision = state.decision(for: assessment)
            scheduleDeadline(&state)
            return decision
        }
    }

    func buttonUp(_ click: PhysicalClick) {
        state.withLock { state in
            var clampedClick = click
            clampedClick.timestamp = state.clamp(click.timestamp)
            state.emit(state.recognizer.buttonUp(clampedClick))
            scheduleDeadline(&state)
        }
    }

    func assessScroll(_ scroll: ScrollSample) -> InputDisposition {
        state.withLock { state in
            var clampedScroll = scroll
            clampedScroll.timestamp = state.clamp(scroll.timestamp)
            let disposition = state.recognizer.assessScroll(clampedScroll)
            scheduleDeadline(&state)
            return disposition
        }
    }

    func apply(_ settings: GestureSettings) {
        state.withLock { state in
            state.settings = settings
            state.reconfigure()
            scheduleDeadline(&state)
        }
    }

    func updateApplicationContext(_ applicationContext: ApplicationContext) {
        state.withLock { state in
            state.applicationContext = applicationContext
            state.reconfigure()
            scheduleDeadline(&state)
        }
    }

    func cancelWindowManipulation(at timestamp: TimeInterval) {
        state.withLock { state in
            state.emit(state.recognizer.cancelWindowManipulation(at: state.clamp(timestamp)))
            scheduleDeadline(&state)
        }
    }

    func reset() {
        state.withLock { state in
            state.contactCounts = [:]
            state.emit(state.recognizer.reset())
            scheduleDeadline(&state)
        }
    }

    private func scheduleDeadline(_ state: inout TouchPipelineState) {
        let deadline = state.recognizer.nextDeadline
        guard deadline != state.scheduledDeadline else {
            return
        }
        state.scheduledDeadline = deadline
        guard let deadline else {
            deadlineTimer.schedule(deadline: .distantFuture, repeating: .never, leeway: Self.deadlineLeeway)
            return
        }
        let delay = max(deadline - ProcessInfo.processInfo.systemUptime, 0)
        deadlineTimer.schedule(deadline: .now() + delay, repeating: .never, leeway: Self.deadlineLeeway)
    }
}

private struct TouchPipelineState {
    var recognizer: any GestureRecognizer
    var settings: GestureSettings
    var applicationContext: ApplicationContext
    let continuation: AsyncStream<TouchPipelineOutput>.Continuation
    var latestTimestamp = -TimeInterval.infinity
    var contactCounts: [TouchDeviceID: Int] = [:]
    var scheduledDeadline: TimeInterval?

    var totalContactCount: Int {
        contactCounts.values.reduce(0, +)
    }

    mutating func clamp(_ timestamp: TimeInterval) -> TimeInterval {
        latestTimestamp = max(latestTimestamp, timestamp)
        return latestTimestamp
    }

    func emit(_ events: [GestureEvent]) {
        guard !events.isEmpty else {
            return
        }
        continuation.yield(.gestureEvents(events))
    }

    mutating func reconfigure() {
        let configuration = GestureRecognizerConfiguration(settings: settings, applicationContext: applicationContext)
        guard configuration != recognizer.configuration else {
            return
        }
        emit(recognizer.configure(configuration))
    }

    func decision(for assessment: ClickAssessment) -> ClickDecision {
        guard assessment.disposition == .pass else {
            return .suppress
        }
        guard let gesture = assessment.clickGesture, settings.isRecognitionActive else {
            return .pass
        }
        let gestureID = GestureID.trackpad(gesture)
        guard let action = settings.resolvedAction(
            for: gestureID,
            cursorBundleIdentifier: applicationContext.cursor.bundleIdentifier,
            frontmostBundleIdentifier: applicationContext.frontmostBundleIdentifier
        ), action != .none, action.isAllowed(for: gestureID) else {
            return .pass
        }
        if case .builtIn(let builtInAction) = action, let conversion = builtInAction.clickConversion {
            return .convert(conversion)
        }
        continuation.yield(.clickAction(gesture, action))
        return .suppress
    }
}
