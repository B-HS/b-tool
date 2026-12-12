import GestureCore
import XCTest
@testable import FourGesture

final class TouchPipelineTests: XCTestCase {
    private static let deadlineDelay: TimeInterval = 0.05
    private static let deadlineWaitLimit = Duration.seconds(2)
    private static let deadlinePollInterval = Duration.milliseconds(10)

    func testEveryCallSeesTimestampsClampedToTheLatestOneSeen() {
        let log = RecognizerCallLog()
        let pipeline = TouchPipeline { PipelineRecordingRecognizer(configuration: $0, log: log) }

        pipeline.process(.pipelineTestFrame(at: 10, contactCount: 1))
        pipeline.process(.pipelineTestFrame(at: 9, contactCount: 1, device: 2))
        pipeline.process(.pipelineTestFrame(at: 11, contactCount: 1))
        _ = pipeline.buttonDown(PhysicalClick(button: .left, timestamp: 5))
        pipeline.buttonUp(PhysicalClick(button: .left, timestamp: 12))
        _ = pipeline.assessScroll(ScrollSample(timestamp: 4, verticalDelta: 1, horizontalDelta: 0, isContinuous: true))
        pipeline.advance(to: 3)
        pipeline.cancelWindowManipulation(at: 2)

        XCTAssertEqual(log.calls, [
            .process(10),
            .process(10),
            .process(11),
            .buttonDown(11),
            .buttonUp(12),
            .assessScroll(12),
            .advance(12),
            .cancelWindowManipulation(12),
        ])
    }

    func testOutputsKeepCallOrderAndSkipEmptyResults() async {
        let log = RecognizerCallLog()
        let pipeline = TouchPipeline { PipelineRecordingRecognizer(configuration: $0, log: log) }

        pipeline.process(.pipelineTestFrame(at: 1, contactCount: 2))
        pipeline.process(.pipelineTestFrame(at: 2, contactCount: 0))
        pipeline.buttonUp(PhysicalClick(button: .left, timestamp: 1.5))
        pipeline.cancelWindowManipulation(at: 3)
        pipeline.process(.pipelineTestFrame(at: 4, contactCount: 1))

        let outputs = await pipeline.outputsUntilReset()

        XCTAssertEqual(outputs, [
            .touchBegan,
            .gestureEvents([PipelineRecordingRecognizer.marker(0, at: 1)]),
            .gestureEvents([PipelineRecordingRecognizer.marker(1, at: 2)]),
            .touchBegan,
            .gestureEvents([PipelineRecordingRecognizer.marker(2, at: 4)]),
        ])
    }

    func testTouchBeganWaitsUntilEveryDeviceIsReleased() async {
        let pipeline = TouchPipeline { PipelineRecordingRecognizer(configuration: $0, log: RecognizerCallLog()) }

        pipeline.process(.pipelineTestFrame(at: 1, contactCount: 1, device: 1))
        pipeline.process(.pipelineTestFrame(at: 2, contactCount: 1, device: 2))
        pipeline.process(.pipelineTestFrame(at: 3, contactCount: 0, device: 1))
        pipeline.process(.pipelineTestFrame(at: 4, contactCount: 1, device: 1))

        let touchBeganCount = await pipeline.outputsUntilReset().filter { $0 == .touchBegan }.count

        XCTAssertEqual(touchBeganCount, 1)
    }

    func testStubRecognizerProducesNoGestureEvents() async {
        let pipeline = TouchPipeline { StubGestureRecognizer(configuration: $0) }

        pipeline.process(.pipelineTestFrame(at: 1, contactCount: 3))
        _ = pipeline.buttonDown(PhysicalClick(button: .left, timestamp: 2))
        pipeline.process(.pipelineTestFrame(at: 3, contactCount: 0))
        pipeline.process(.pipelineTestFrame(at: 4, contactCount: 1))

        var iterator = pipeline.outputs.makeAsyncIterator()
        let first = await iterator.next()
        let second = await iterator.next()

        XCTAssertEqual(first, .touchBegan)
        XCTAssertEqual(second, .touchBegan)
    }

    func testTimerCallsAdvanceAtNextDeadline() async throws {
        let log = RecognizerCallLog()
        let pipeline = TouchPipeline {
            PipelineRecordingRecognizer(configuration: $0, log: log, deadlineDelay: Self.deadlineDelay)
        }
        let frameTimestamp = ProcessInfo.processInfo.systemUptime
        let deadline = frameTimestamp + Self.deadlineDelay

        pipeline.process(.pipelineTestFrame(at: frameTimestamp, contactCount: 1))

        let clock = ContinuousClock()
        let waitEnd = clock.now.advanced(by: Self.deadlineWaitLimit)
        while advanceTimestamps(in: log).isEmpty, clock.now < waitEnd {
            try await Task.sleep(for: Self.deadlinePollInterval)
        }
        let advanceTimestamps = advanceTimestamps(in: log)
        XCTAssertEqual(advanceTimestamps.count, 1)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(advanceTimestamps.first), deadline)
        let outputs = await pipeline.outputsUntilReset()
        XCTAssertEqual(outputs.last, .gestureEvents([
            PipelineRecordingRecognizer.marker(1, at: try XCTUnwrap(advanceTimestamps.first)),
        ]))
    }

    func testClickWithConvertibleActionIsRewrittenInPlace() {
        let pipeline = clickPipeline(binding: .builtIn(.middleClick))

        XCTAssertEqual(pipeline.buttonDown(PhysicalClick(button: .left, timestamp: 1)), .convert(.middle))
    }

    func testClickWithOtherActionIsSuppressedAndQueued() async {
        let pipeline = clickPipeline(binding: .builtIn(.missionControl))

        let decision = pipeline.buttonDown(PhysicalClick(button: .left, timestamp: 1))
        let outputs = await pipeline.outputsUntilReset()

        XCTAssertEqual(decision, .suppress)
        XCTAssertEqual(outputs, [.clickAction(.threeFingerClick, .builtIn(.missionControl))])
    }

    func testClickWithoutEffectiveActionPasses() {
        XCTAssertEqual(clickPipeline(binding: nil).buttonDown(PhysicalClick(button: .left, timestamp: 1)), .pass)
        XCTAssertEqual(clickPipeline(binding: GestureAction.none).buttonDown(PhysicalClick(button: .left, timestamp: 1)), .pass)
        XCTAssertEqual(
            clickPipeline(binding: .builtIn(.middleClick), isEnabled: false)
                .buttonDown(PhysicalClick(button: .left, timestamp: 1)),
            .pass
        )
    }

    func testSuppressedClickReportsAssessmentEventsBeforeDeciding() async {
        let assessment = ClickAssessment(disposition: .suppress, clickGesture: .threeFingerClick, events: [
            .windowManipulation(.ended),
        ])
        let pipeline = TouchPipeline {
            PipelineRecordingRecognizer(configuration: $0, log: RecognizerCallLog(), clickAssessment: assessment)
        }
        pipeline.apply(settings(binding: .builtIn(.missionControl)))

        let decision = pipeline.buttonDown(PhysicalClick(button: .left, timestamp: 1))
        let outputs = await pipeline.outputsUntilReset()

        XCTAssertEqual(decision, .suppress)
        XCTAssertEqual(outputs, [.gestureEvents([.windowManipulation(.ended)])])
    }

    func testConfigurationDropsContextExcludedGesturesAndSkipsUnchangedOnes() {
        let log = RecognizerCallLog()
        let pipeline = TouchPipeline { PipelineRecordingRecognizer(configuration: $0, log: log) }
        var settings = GestureSettings.defaults
        settings.trackpadBindings.global[.threeSwipeLeft] = GestureBinding(.builtIn(.nextTab))

        pipeline.apply(settings)
        pipeline.apply(settings)
        pipeline.updateApplicationContext(ApplicationContext(
            cursor: CursorApplication(bundleIdentifier: "com.apple.Safari", isOverFinderScrollArea: false)
        ))
        pipeline.updateApplicationContext(ApplicationContext(
            cursor: CursorApplication(bundleIdentifier: "com.apple.finder", isOverFinderScrollArea: true)
        ))

        let configurations = log.calls.compactMap { call -> GestureRecognizerConfiguration? in
            guard case .configure(let configuration) = call else {
                return nil
            }
            return configuration
        }
        XCTAssertEqual(configurations.count, 3)
        XCTAssertTrue(configurations[0].isEnabled)
        XCTAssertTrue(configurations[0].availableGestures.contains(.trackpad(.threeSwipeLeft)))
        XCTAssertTrue(configurations[0].availableGestures.contains(.trackpad(.oneFixOneSlide)))
        XCTAssertFalse(configurations[1].availableGestures.contains(.trackpad(.threeSwipeLeft)))
        XCTAssertTrue(configurations[1].availableGestures.contains(.trackpad(.oneFixOneSlide)))
        XCTAssertTrue(configurations[2].availableGestures.contains(.trackpad(.threeSwipeLeft)))
        XCTAssertFalse(configurations[2].availableGestures.contains(.trackpad(.oneFixOneSlide)))
    }

    private func clickPipeline(binding: GestureAction?, isEnabled: Bool = true) -> TouchPipeline {
        let assessment = ClickAssessment(disposition: .pass, clickGesture: .threeFingerClick, events: [])
        let pipeline = TouchPipeline {
            PipelineRecordingRecognizer(configuration: $0, log: RecognizerCallLog(), clickAssessment: assessment)
        }
        var settings = settings(binding: binding)
        settings.isEnabled = isEnabled
        pipeline.apply(settings)
        return pipeline
    }

    private func settings(binding: GestureAction?) -> GestureSettings {
        var settings = GestureSettings.defaults
        settings.trackpadBindings.global[.threeFingerClick] = binding.map { GestureBinding($0) }
        return settings
    }

    private func advanceTimestamps(in log: RecognizerCallLog) -> [TimeInterval] {
        log.calls.compactMap { call in
            guard case .advance(let timestamp) = call else {
                return nil
            }
            return timestamp
        }
    }
}
