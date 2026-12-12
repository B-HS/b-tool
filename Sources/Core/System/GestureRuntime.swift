import AppKit
import ApplicationServices
import Foundation
import GestureCore
import Observation
import OSLog

@MainActor
@Observable
final class GestureRuntime: GestureRuntimeControlling {
    private static let permissionPollInterval = Duration.seconds(1)
    private static let wakeRebuildDelay = Duration.seconds(1)
    private static let hotplugRebuildDelay = Duration.seconds(1)

    private(set) var status = GestureRuntimeStatus.initial
    private(set) var systemGestureConflicts: [SystemGestureConflict] = []

    private let presenter: any GestureFeedbackPresenting
    private let pipeline: TouchPipeline
    private let bridge: MultitouchBridge
    private let effects: SystemEffects
    private let lifecycle = SystemLifecycleObserver()
    private let frameReception = FrameReceptionMonitor()

    @ObservationIgnored private var settings = TouchPipeline.inactiveSettings
    @ObservationIgnored private var applicationContext = ApplicationContext()
    @ObservationIgnored private var enabledSystemGestures: Set<SystemTrackpadGesture> = []
    @ObservationIgnored private var deviceController: MultitouchDeviceController?
    @ObservationIgnored private var hotplugMonitor: MultitouchHotplugMonitor?
    @ObservationIgnored private var isSessionActive = true
    @ObservationIgnored private var hasObservedTouch = false
    @ObservationIgnored private var outputTask: Task<Void, Never>?
    @ObservationIgnored private var permissionTask: Task<Void, Never>?
    @ObservationIgnored private var rebuildTask: Task<Void, Never>?
    @ObservationIgnored private var activeWindowManipulation: WindowManipulationMode?
    @ObservationIgnored private var isAutoScrollActive = false
    @ObservationIgnored private var activeDrawingMethod: CharacterDrawingMethod?

    convenience init(
        presenter: any GestureFeedbackPresenting,
        makeRecognizer: @escaping @Sendable (GestureRecognizerConfiguration) -> any GestureRecognizer
    ) {
        self.init(presenter: presenter, makeRecognizer: makeRecognizer) { pipeline, presenter in
            .live(pipeline: pipeline, presenter: presenter)
        }
    }

    init(
        presenter: any GestureFeedbackPresenting,
        makeRecognizer: (GestureRecognizerConfiguration) -> any GestureRecognizer,
        makeEffects: (TouchPipeline, any GestureFeedbackPresenting) -> SystemEffects
    ) {
        let pipeline = TouchPipeline(makeRecognizer: makeRecognizer)
        self.presenter = presenter
        self.pipeline = pipeline
        bridge = MultitouchBridge(pipeline: pipeline)
        effects = makeEffects(pipeline, presenter)
    }

    func start(with settings: GestureSettings) {
        guard !status.isRunning else {
            apply(settings)
            return
        }
        updateStatus { $0.isRunning = true }
        apply(settings)
        consumeOutputsIfNeeded()
        lifecycle.start { [weak self] event in
            self?.handleLifecycle(event)
        }
        enabledSystemGestures = SystemTrackpadPreferences.enabledGestures()
        updateConflicts()
        updateFrontmostApplication()
        startHotplugMonitorIfNeeded()
        startDevices()
        watchPermission()
    }

    func apply(_ settings: GestureSettings) {
        let wasRecognitionActive = self.settings.isRecognitionActive
        self.settings = settings
        pipeline.apply(settings)
        if wasRecognitionActive, !settings.isRecognitionActive {
            pipeline.reset()
        }
        updateConflicts()
        if wasRecognitionActive != settings.isRecognitionActive {
            updateEventTap()
        }
    }

    func stop() {
        guard status.isRunning else {
            return
        }
        permissionTask?.cancel()
        permissionTask = nil
        rebuildTask?.cancel()
        rebuildTask = nil
        lifecycle.stop()
        effects.eventTap.removeEventTap()
        stopDevices()
        updateStatus { status in
            status.availability = .unknown
            status.isRunning = false
            status.isEventTapActive = false
        }
    }

    func touchFrames() -> AsyncStream<TouchFrame> {
        bridge.makeFrameStream()
    }

    func openTrackpadSettings() {
        SystemTrackpadPreferences.openSettings()
    }

    func handleOutput(_ output: TouchPipelineOutput) {
        switch output {
        case .touchBegan:
            noteTouchObserved()
            refreshCursorApplication()
        case .touchEnded:
            refreshCursorApplication()
        case .gestureEvents(let events):
            for event in events {
                handleGestureEvent(event)
            }
        case .clickAction(let gesture, let action):
            updateStatus { $0.lastRecognizedGesture = .trackpad(gesture) }
            guard isSessionActive else {
                return
            }
            effects.actions.perform(
                action,
                for: .trackpad(gesture),
                in: applicationContext,
                options: settings.actionOptions
            )
        }
    }

    private func updateStatus(_ change: (inout GestureRuntimeStatus) -> Void) {
        var updated = status
        change(&updated)
        if updated != status {
            status = updated
        }
    }

    private func updateConflicts() {
        let conflicts = SystemTrackpadPreferences.conflicts(
            settings: settings,
            enabledSystemGestures: enabledSystemGestures
        )
        if systemGestureConflicts != conflicts {
            systemGestureConflicts = conflicts
        }
    }

    private func consumeOutputsIfNeeded() {
        guard outputTask == nil else {
            return
        }
        let outputs = pipeline.outputs
        outputTask = Task { @MainActor [weak self] in
            for await output in outputs {
                self?.handleOutput(output)
            }
        }
    }

    private func handleLifecycle(_ event: SystemLifecycleEvent) {
        switch event {
        case .willSleep:
            rebuildTask?.cancel()
            stopDevices()
            updateEventTap()
        case .didWake:
            scheduleDeviceRebuild(after: Self.wakeRebuildDelay)
        case .sessionDidResignActive:
            isSessionActive = false
            rebuildTask?.cancel()
            stopDevices()
            updateEventTap()
        case .sessionDidBecomeActive:
            isSessionActive = true
            scheduleDeviceRebuild(after: Self.wakeRebuildDelay)
        case .applicationDidBecomeActive:
            updateEventTap()
            enabledSystemGestures = SystemTrackpadPreferences.enabledGestures()
            updateConflicts()
        case .frontmostApplicationDidChange:
            updateFrontmostApplication()
        }
    }

    private func startDevices() {
        guard status.isRunning, isSessionActive, let deviceController = loadDeviceController() else {
            return
        }
        let inventory = deviceController.start()
        updateStatus { status in
            status.devices = inventory.trackpads
            status.availability = inventory.trackpads.isEmpty ? .noTrackpad : .available
        }
        watchFrameReception(inventory)
        updateEventTap()
    }

    private func stopDevices() {
        frameReception.stop()
        deviceController?.stop()
        updateStatus { $0.devices = [] }
        pipeline.reset()
    }

    private func loadDeviceController() -> MultitouchDeviceController? {
        if let deviceController {
            return deviceController
        }
        switch MultitouchFramework.load() {
        case .success(let framework):
            let controller = MultitouchDeviceController(framework: framework, bridge: bridge)
            deviceController = controller
            return controller
        case .failure(let unavailable):
            Logger.coreMultitouch.coreLog(
                .error,
                "MultitouchSupport unavailable, missing \(unavailable.missingSymbols.joined(separator: ","))"
            )
            updateStatus { $0.availability = .frameworkUnavailable(missingSymbols: unavailable.missingSymbols) }
            return nil
        }
    }

    private func scheduleDeviceRebuild(after delay: Duration) {
        rebuildTask?.cancel()
        rebuildTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: delay)
            guard let self, !Task.isCancelled, self.status.isRunning else {
                return
            }
            self.rebuildTask = nil
            self.stopDevices()
            self.startDevices()
        }
    }

    private func startHotplugMonitorIfNeeded() {
        guard hotplugMonitor == nil else {
            return
        }
        let monitor = MultitouchHotplugMonitor { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.status.isRunning else {
                    return
                }
                self.scheduleDeviceRebuild(after: Self.hotplugRebuildDelay)
            }
        }
        hotplugMonitor = monitor
        monitor.start()
    }

    private func watchFrameReception(_ inventory: MultitouchDeviceInventory) {
        frameReception.stop()
        guard !hasObservedTouch, !inventory.trackpads.isEmpty, inventory.otherDeviceCount == 0 else {
            return
        }
        frameReception.start { [weak self] in
            guard let self, !self.hasObservedTouch, !self.status.devices.isEmpty else {
                return
            }
            Logger.coreMultitouch.coreLog(.notice, "trackpad scrolling seen without multitouch frames")
            self.updateStatus { $0.availability = .framesNotReceived }
        }
    }

    private func noteTouchObserved() {
        guard !hasObservedTouch else {
            return
        }
        hasObservedTouch = true
        frameReception.stop()
        if status.availability == .framesNotReceived {
            updateStatus { $0.availability = .available }
        }
    }

    private func watchPermission() {
        permissionTask?.cancel()
        permissionTask = Task { @MainActor [weak self] in
            repeat {
                self?.updateEventTap()
                try? await Task.sleep(for: Self.permissionPollInterval)
            } while self != nil && !Task.isCancelled
        }
    }

    private func updateEventTap() {
        guard status.isRunning else {
            return
        }
        let needsEventTap = AXIsProcessTrusted() && settings.isRecognitionActive && !status.devices.isEmpty
        if needsEventTap, !effects.eventTap.isEventTapActive {
            effects.eventTap.installEventTap()
        }
        if !needsEventTap, effects.eventTap.isEventTapActive {
            effects.eventTap.removeEventTap()
        }
        let isEventTapActive = effects.eventTap.isEventTapActive
        updateStatus { $0.isEventTapActive = isEventTapActive }
    }

    private func updateFrontmostApplication() {
        let frontmostBundleIdentifier = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        guard applicationContext.frontmostBundleIdentifier != frontmostBundleIdentifier else {
            return
        }
        applicationContext.frontmostBundleIdentifier = frontmostBundleIdentifier
        pipeline.updateApplicationContext(applicationContext)
    }

    private func refreshCursorApplication() {
        guard settings.isRecognitionActive else {
            return
        }
        Task { @MainActor [weak self, locator = effects.cursorApplication] in
            guard let cursorApplication = await locator.locate(), let self,
                  self.applicationContext.cursor != cursorApplication else {
                return
            }
            self.applicationContext.cursor = cursorApplication
            self.pipeline.updateApplicationContext(self.applicationContext)
            let excludedGestures = self.applicationContext.excludedGestures.map(\.rawValue).sorted()
            Logger.coreRuntime.coreLog(
                .debug,
                "cursor application \(cursorApplication.bundleIdentifier ?? "unknown"), excluded \(excludedGestures)"
            )
        }
    }

    private func handleGestureEvent(_ event: GestureEvent) {
        switch event {
        case .discrete(let gesture):
            performDiscreteAction(for: gesture)
        case .windowManipulation(let windowManipulationEvent):
            handleWindowManipulation(windowManipulationEvent)
        case .autoScroll(let autoScrollEvent):
            handleAutoScroll(autoScrollEvent)
        case .characterDrawing(let drawingEvent):
            handleCharacterDrawing(drawingEvent)
        }
    }

    private func performDiscreteAction(for gesture: GestureID) {
        updateStatus { $0.lastRecognizedGesture = gesture }
        guard isSessionActive, settings.isRecognitionActive,
              let action = settings.resolvedAction(
                  for: gesture,
                  cursorBundleIdentifier: applicationContext.cursor.bundleIdentifier,
                  frontmostBundleIdentifier: applicationContext.frontmostBundleIdentifier
              ),
              action != .none, action.isAllowed(for: gesture)
        else {
            return
        }
        effects.actions.perform(action, for: gesture, in: applicationContext, options: settings.actionOptions)
    }

    private func handleWindowManipulation(_ event: WindowManipulationEvent) {
        switch event {
        case .began(let mode):
            guard activeWindowManipulation == nil else {
                return
            }
            activeWindowManipulation = mode
            effects.windowManipulation.beginWindowManipulation(mode) { [weak self] in
                self?.pipeline.cancelWindowManipulation(at: ProcessInfo.processInfo.systemUptime)
            }
        case .modeChanged(let mode):
            guard activeWindowManipulation != nil else {
                return
            }
            activeWindowManipulation = mode
            effects.windowManipulation.changeWindowManipulationMode(to: mode)
        case .ended:
            guard activeWindowManipulation != nil else {
                return
            }
            activeWindowManipulation = nil
            effects.windowManipulation.endWindowManipulation()
        }
    }

    private func handleAutoScroll(_ event: AutoScrollEvent) {
        switch event {
        case .began(let edge):
            guard !isAutoScrollActive else {
                return
            }
            isAutoScrollActive = true
            effects.autoScroll.beginAutoScroll(from: edge)
        case .changed(let verticalPixels):
            guard isAutoScrollActive else {
                return
            }
            effects.autoScroll.autoScroll(verticalPixels: verticalPixels)
        case .ended:
            guard isAutoScrollActive else {
                return
            }
            isAutoScrollActive = false
            effects.autoScroll.endAutoScroll()
        }
    }

    private func handleCharacterDrawing(_ event: CharacterDrawingEvent) {
        switch event {
        case .began(let method, _):
            guard activeDrawingMethod == nil else {
                return
            }
            activeDrawingMethod = method
            if method == .oneFinger {
                effects.drawingCursor.saveCursorForDrawing()
            }
            presenter.present(event)
            if method == .oneFinger {
                effects.drawingCursor.hideCursorForDrawing()
            }
        case .extended, .hinted, .hintCleared:
            guard activeDrawingMethod != nil else {
                return
            }
            presenter.present(event)
        case .ended, .cancelled:
            guard let method = activeDrawingMethod else {
                return
            }
            activeDrawingMethod = nil
            if method == .oneFinger {
                effects.drawingCursor.restoreCursorAfterDrawing()
            }
            presenter.present(event)
        }
    }
}
