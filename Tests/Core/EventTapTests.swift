import CoreGraphics
import GestureCore
import XCTest
@testable import FourGesture

final class EventTapTests: XCTestCase {
    private static let scrollPixels: Int32 = 6
    private static let middleButtonNumber: Int64 = 2
    private static let threeFingerClick = ClickAssessment(disposition: .pass, clickGesture: .threeFingerClick, events: [])

    func testSyntheticEventsPassUntouchedWithoutReachingTheRecognizer() throws {
        let log = RecognizerCallLog()
        let tap = EventTap(pipeline: pipeline(log: log, clickAssessment: Self.threeFingerClick, binding: .builtIn(.middleClick)))
        let down = try mouseEvent(.leftMouseDown, isSynthetic: true)
        let up = try mouseEvent(.leftMouseUp, isSynthetic: true)
        let scroll = try scrollEvent(isSynthetic: true)

        XCTAssertTrue(tap.handle(.leftMouseDown, down) === down)
        XCTAssertTrue(tap.handle(.leftMouseUp, up) === up)
        XCTAssertTrue(tap.handle(.scrollWheel, scroll) === scroll)
        XCTAssertEqual(down.type, .leftMouseDown)
        XCTAssertTrue(recognizerInputCalls(in: log).isEmpty)
    }

    func testMiddleClickConversionRewritesThePhysicalPairInPlace() throws {
        let log = RecognizerCallLog()
        let tap = EventTap(pipeline: pipeline(log: log, clickAssessment: Self.threeFingerClick, binding: .builtIn(.middleClick)))

        let down = try XCTUnwrap(tap.handle(.leftMouseDown, try mouseEvent(.leftMouseDown)))
        let dragged = try XCTUnwrap(tap.handle(.leftMouseDragged, try mouseEvent(.leftMouseDragged)))
        let up = try XCTUnwrap(tap.handle(.leftMouseUp, try mouseEvent(.leftMouseUp)))

        XCTAssertEqual([down.type, dragged.type, up.type], [.otherMouseDown, .otherMouseDragged, .otherMouseUp])
        XCTAssertEqual(down.getIntegerValueField(.mouseEventButtonNumber), Self.middleButtonNumber)
        XCTAssertEqual(up.getIntegerValueField(.mouseEventButtonNumber), Self.middleButtonNumber)
        XCTAssertEqual(recognizerInputCalls(in: log).count, 2)
    }

    func testOpenLinkConversionAddsCommandToALeftClick() throws {
        let tap = EventTap(pipeline: pipeline(clickAssessment: Self.threeFingerClick, binding: .builtIn(.openLinkInNewTab)))

        let down = try XCTUnwrap(tap.handle(.leftMouseDown, try mouseEvent(.leftMouseDown)))

        XCTAssertEqual(down.type, .leftMouseDown)
        XCTAssertTrue(down.flags.contains(.maskCommand))
    }

    func testSuppressedClickDropsDownDraggedAndUp() throws {
        let log = RecognizerCallLog()
        let suppressed = ClickAssessment(disposition: .suppress, clickGesture: nil, events: [])
        let tap = EventTap(pipeline: pipeline(log: log, clickAssessment: suppressed, binding: nil))

        XCTAssertNil(tap.handle(.leftMouseDown, try mouseEvent(.leftMouseDown)))
        XCTAssertNil(tap.handle(.leftMouseDragged, try mouseEvent(.leftMouseDragged)))
        XCTAssertNil(tap.handle(.leftMouseUp, try mouseEvent(.leftMouseUp)))
        XCTAssertEqual(recognizerInputCalls(in: log).count, 2)
    }

    func testClickWithoutEffectiveActionPassesUnchanged() throws {
        let tap = EventTap(pipeline: pipeline(clickAssessment: Self.threeFingerClick, binding: nil))
        let down = try mouseEvent(.rightMouseDown, button: .right)

        let handled = try XCTUnwrap(tap.handle(.rightMouseDown, down))

        XCTAssertTrue(handled === down)
        XCTAssertEqual(handled.type, .rightMouseDown)
    }

    func testScrollIsSuppressedWithoutAssessmentWhileAClickIsConvertedToMiddle() throws {
        let log = RecognizerCallLog()
        let tap = EventTap(pipeline: pipeline(log: log, clickAssessment: Self.threeFingerClick, binding: .builtIn(.middleClick)))

        _ = tap.handle(.leftMouseDown, try mouseEvent(.leftMouseDown))
        XCTAssertNil(tap.handle(.scrollWheel, try scrollEvent()))
        _ = tap.handle(.leftMouseUp, try mouseEvent(.leftMouseUp))
        XCTAssertNotNil(tap.handle(.scrollWheel, try scrollEvent()))

        XCTAssertEqual(recognizerInputCalls(in: log).filter(\.isScrollAssessment).count, 1)
    }

    func testScrollFollowsTheRecognizerAssessment() throws {
        let passing = EventTap(pipeline: pipeline(scrollDisposition: .pass))
        let suppressing = EventTap(pipeline: pipeline(scrollDisposition: .suppress))

        XCTAssertNotNil(passing.handle(.scrollWheel, try scrollEvent()))
        XCTAssertNil(suppressing.handle(.scrollWheel, try scrollEvent()))
    }

    func testDisabledTapReportsButtonsReleasedWhileItWasOffAndForgetsTheirPairs() throws {
        let log = RecognizerCallLog()
        let tap = EventTap(
            pipeline: pipeline(log: log, clickAssessment: Self.threeFingerClick, binding: .builtIn(.middleClick)),
            isButtonPressed: { _ in false }
        )
        let notification = try mouseEvent(.leftMouseDown)
        _ = tap.handle(.leftMouseDown, try mouseEvent(.leftMouseDown))

        XCTAssertTrue(tap.handle(.tapDisabledByTimeout, notification) === notification)

        XCTAssertEqual(buttonUpCount(in: log), 1)
        XCTAssertNotNil(tap.handle(.scrollWheel, try scrollEvent()))
        let up = try XCTUnwrap(tap.handle(.leftMouseUp, try mouseEvent(.leftMouseUp)))
        XCTAssertEqual(up.type, .leftMouseUp)
        XCTAssertFalse(tap.isEventTapActive)
    }

    func testDisabledTapKeepsTheConversionOfAButtonThatIsStillHeld() throws {
        let log = RecognizerCallLog()
        let tap = EventTap(
            pipeline: pipeline(log: log, clickAssessment: Self.threeFingerClick, binding: .builtIn(.middleClick)),
            isButtonPressed: { $0 == .left }
        )
        _ = tap.handle(.leftMouseDown, try mouseEvent(.leftMouseDown))

        _ = tap.handle(.tapDisabledByUserInput, try mouseEvent(.leftMouseDown))
        let up = try XCTUnwrap(tap.handle(.leftMouseUp, try mouseEvent(.leftMouseUp)))

        XCTAssertEqual(up.type, .otherMouseUp)
        XCTAssertEqual(buttonUpCount(in: log), 1)
    }

    func testDisabledTapWithoutPendingClicksReportsNothing() throws {
        let log = RecognizerCallLog()
        let tap = EventTap(pipeline: pipeline(log: log), isButtonPressed: { _ in false })

        _ = tap.handle(.tapDisabledByTimeout, try mouseEvent(.leftMouseDown))

        XCTAssertTrue(recognizerInputCalls(in: log).isEmpty)
    }

    private func pipeline(
        log: RecognizerCallLog = RecognizerCallLog(),
        clickAssessment: ClickAssessment = .pass,
        scrollDisposition: InputDisposition = .pass,
        binding: GestureAction? = nil
    ) -> TouchPipeline {
        let pipeline = TouchPipeline {
            PipelineRecordingRecognizer(
                configuration: $0,
                log: log,
                clickAssessment: clickAssessment,
                scrollDisposition: scrollDisposition
            )
        }
        var settings = GestureSettings.defaults
        settings.trackpadBindings.global[.threeFingerClick] = binding.map { GestureBinding($0) }
        pipeline.apply(settings)
        return pipeline
    }

    private func mouseEvent(_ type: CGEventType, button: CGMouseButton = .left, isSynthetic: Bool = false) throws -> CGEvent {
        let event = try XCTUnwrap(CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: .zero, mouseButton: button))
        markIfSynthetic(event, isSynthetic)
        return event
    }

    private func scrollEvent(isSynthetic: Bool = false) throws -> CGEvent {
        let event = try XCTUnwrap(CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 1,
            wheel1: Self.scrollPixels,
            wheel2: 0,
            wheel3: 0
        ))
        markIfSynthetic(event, isSynthetic)
        return event
    }

    private func markIfSynthetic(_ event: CGEvent, _ isSynthetic: Bool) {
        if isSynthetic {
            event.setIntegerValueField(.eventSourceUserData, value: SyntheticInputPoster.eventUserData)
        }
    }

    private func buttonUpCount(in log: RecognizerCallLog) -> Int {
        log.calls.count { call in
            if case .buttonUp = call {
                return true
            }
            return false
        }
    }

    private func recognizerInputCalls(in log: RecognizerCallLog) -> [RecognizerCallLog.Call] {
        log.calls.filter { call in
            switch call {
            case .buttonDown, .buttonUp, .assessScroll:
                true
            default:
                false
            }
        }
    }
}

extension RecognizerCallLog.Call {
    fileprivate var isScrollAssessment: Bool {
        if case .assessScroll = self {
            return true
        }
        return false
    }
}
