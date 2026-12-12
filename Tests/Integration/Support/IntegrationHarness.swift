import Foundation
import GestureCore
import GestureEngine
import XCTest
@testable import FourGesture

@MainActor
final class IntegrationHarness {
    private static let scriptClockOffset: TimeInterval = 1_000_000
    private static let cursorLookupYieldLimit = 100

    let effects: RuntimeRecordingEffects
    let actions: RecordingActionEffects
    let runtime: GestureRuntime
    var script: TouchFrameScript
    private let pipeline: TouchPipeline
    private var outputs: AsyncStream<TouchPipelineOutput>.Iterator
    private var settings: GestureSettings
    private var playedFrameCount = 0

    init(settings: GestureSettings = .defaults, cursorApplication: CursorApplication? = nil) throws {
        let effects = RuntimeRecordingEffects()
        let actions = RecordingActionEffects()
        var capturedPipeline: TouchPipeline?
        runtime = GestureRuntime(
            presenter: effects,
            makeRecognizer: { DelimitedTrackpadGestureRecognizer(configuration: $0) },
            makeEffects: { pipeline, _ in
                capturedPipeline = pipeline
                return effects.systemEffects(actions: GestureActionPerformer(
                    input: actions,
                    windows: actions,
                    system: actions,
                    presenter: actions,
                    isAccessibilityTrusted: { true },
                    isScreenLocked: { false }
                ))
            }
        )
        let pipeline = try XCTUnwrap(capturedPipeline)
        effects.cursorApplication = cursorApplication
        self.effects = effects
        self.actions = actions
        self.pipeline = pipeline
        self.settings = settings
        outputs = pipeline.outputs.makeAsyncIterator()
        script = TouchFrameScript(startTime: ProcessInfo.processInfo.systemUptime + Self.scriptClockOffset)
        runtime.apply(settings)
    }

    var lastFrameTime: TimeInterval {
        script.frames.last?.timestamp ?? script.currentTime
    }

    func apply(_ settings: GestureSettings) async {
        self.settings = settings
        runtime.apply(settings)
        await deliverPendingOutputs()
    }

    func play() async {
        let pending = script.frames[playedFrameCount...]
        playedFrameCount = script.frames.count
        for frame in pending {
            pipeline.process(frame)
            await deliverPendingOutputs()
        }
    }

    @discardableResult
    func click(_ button: MouseButton = .left, after delay: TimeInterval = 0) async -> ClickDecision {
        let decision = pipeline.buttonDown(PhysicalClick(button: button, timestamp: lastFrameTime + delay))
        await deliverPendingOutputs()
        return decision
    }

    func release(_ button: MouseButton = .left) async {
        pipeline.buttonUp(PhysicalClick(button: button, timestamp: lastFrameTime))
        await deliverPendingOutputs()
    }

    func scroll(verticalDelta: Double, isContinuous: Bool = true) -> InputDisposition {
        pipeline.assessScroll(ScrollSample(
            timestamp: lastFrameTime,
            verticalDelta: verticalDelta,
            horizontalDelta: 0,
            isContinuous: isContinuous
        ))
    }

    func advance(by duration: TimeInterval) async {
        pipeline.advance(to: lastFrameTime + duration)
        await readUntilDelimiter()
    }

    func deliverPendingOutputs() async {
        pipeline.advance(to: -.infinity)
        await readUntilDelimiter()
    }

    private func readUntilDelimiter() async {
        while let output = await nextOutput() {
            guard case .gestureEvents(let events) = output, events.last == DelimitedTrackpadGestureRecognizer.delimiter else {
                await deliver(output)
                continue
            }
            let gestureEvents = Array(events.dropLast())
            if !gestureEvents.isEmpty {
                await deliver(.gestureEvents(gestureEvents))
            }
            return
        }
    }

    private func nextOutput() async -> TouchPipelineOutput? {
        var iterator = outputs
        let output = await iterator.next(isolation: #isolation)
        outputs = iterator
        return output
    }

    private func deliver(_ output: TouchPipelineOutput) async {
        let lookupCount = effects.cursorApplicationLookupCount
        runtime.handleOutput(output)
        guard output == .touchBegan || output == .touchEnded, settings.isRecognitionActive else {
            return
        }
        for _ in 0..<Self.cursorLookupYieldLimit where effects.cursorApplicationLookupCount == lookupCount {
            await Task.yield()
        }
        XCTAssertGreaterThan(effects.cursorApplicationLookupCount, lookupCount, "\(output) did not look up the cursor application")
    }
}
