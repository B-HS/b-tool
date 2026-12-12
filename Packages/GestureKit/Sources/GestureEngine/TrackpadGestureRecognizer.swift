import Foundation
import GestureCore

/// Recognizes trackpad gestures from touch frames, physical clicks and elapsed time.
///
/// Each gesture family keeps its own state and sees every frame. Window manipulation takes over all
/// frames while it is pending or active, character drawing leaves only Two-Fix double taps to the other
/// families while it is visible, and overlapping gestures are arbitrated in one place.
public struct TrackpadGestureRecognizer: GestureRecognizer {
    private struct TouchSession: Sendable {
        var hadClick = false
        var hasRecognizedGesture = false
        var isWaitingForLift = false
    }

    private static let threeFingerSwipes: Set<TrackpadGesture> = [.threeSwipeUp, .threeSwipeDown, .threeSwipeLeft, .threeSwipeRight]
    private static let threeFingerPinches: Set<TrackpadGesture> = [.threeFingerPinchIn, .threeFingerPinchOut]

    public private(set) var configuration: GestureRecognizerConfiguration
    private var thresholds: GestureThresholds
    private var preprocessor = TouchPreprocessor()
    private var previousFrame = PreparedFrame.empty
    private var families = GestureFamilies()
    private var windowManipulation: WindowManipulationSession?
    private var autoScroll: AutoScrollSession?
    private var characterDrawing = CharacterDrawingRecognizer()
    private var touchSession = TouchSession()
    private var pressedButtons: Set<MouseButton> = []
    private var latestTimestamp = -TimeInterval.infinity
    private var fourFingerTapDeadline: TimeInterval?

    public var nextDeadline: TimeInterval? {
        [fourFingerTapDeadline, characterDrawing.hintDeadline].compactMap { $0 }.min()
    }

    public init(configuration: GestureRecognizerConfiguration) {
        self.configuration = configuration
        thresholds = GestureThresholds(parameters: configuration.parameters)
    }

    public mutating func configure(_ configuration: GestureRecognizerConfiguration) -> [GestureEvent] {
        let previous = self.configuration
        self.configuration = configuration
        thresholds = GestureThresholds(parameters: configuration.parameters)
        guard configuration.isEnabled else {
            return endGestures()
        }
        let events = characterDrawing.apply(configuration.characterRecognition)
        if previous.parameters.handedness != configuration.parameters.handedness {
            preprocessor.forgetFingers()
            families = GestureFamilies()
            characterDrawing.abandonStarts()
            waitForLift()
        }
        if !previous.isEnabled {
            waitForLift()
        }
        return events
    }

    public mutating func process(_ frame: TouchFrame) -> [GestureEvent] {
        var events = settleDeadlines(at: frame.timestamp)
        observe(frame.timestamp)
        guard let prepared = preprocessor.prepare(frame, handedness: configuration.parameters.handedness) else {
            return events
        }
        let context = RecognitionContext(
            frame: prepared,
            previous: previousFrame,
            thresholds: thresholds,
            handedness: configuration.parameters.handedness,
            isButtonPressed: !pressedButtons.isEmpty,
            characterRecognition: configuration.characterRecognition
        )
        previousFrame = prepared
        events += recognize(context)
        if prepared.fingers.isEmpty {
            touchSession = TouchSession()
        }
        return events
    }

    public mutating func advance(to timestamp: TimeInterval) -> [GestureEvent] {
        guard timestamp > latestTimestamp else {
            return []
        }
        observe(timestamp)
        return settleDeadlines(at: timestamp)
    }

    public mutating func buttonDown(_ click: PhysicalClick) -> ClickAssessment {
        let events = settleDeadlines(at: click.timestamp)
        observe(click.timestamp)
        pressedButtons.insert(click.button)
        guard configuration.isEnabled else {
            return ClickAssessment(disposition: .pass, clickGesture: nil, events: events)
        }
        if !previousFrame.fingers.isEmpty {
            touchSession.hadClick = true
        }
        if windowManipulation != nil {
            return ClickAssessment(disposition: .suppress, clickGesture: nil, events: events + endWindowManipulation())
        }
        if characterDrawing.isDrawing {
            return ClickAssessment(disposition: .suppress, clickGesture: nil, events: events + characterDrawing.cancel())
        }
        characterDrawing.abandonStarts()
        let isClaimedByOneFixTap = click.button == .left
            && (isAvailable(.oneFixLeftTap) || isAvailable(.oneFixRightTap))
            && families.oneFixTap.isClaimingClick(at: click.timestamp, thresholds: thresholds)
        return ClickAssessment(
            disposition: isClaimedByOneFixTap ? .suppress : .pass,
            clickGesture: Self.clickGesture(fingerCount: previousFrame.count),
            events: events
        )
    }

    public mutating func buttonUp(_ click: PhysicalClick) -> [GestureEvent] {
        let events = settleDeadlines(at: click.timestamp)
        observe(click.timestamp)
        pressedButtons.remove(click.button)
        return events
    }

    public mutating func assessScroll(_ scroll: ScrollSample) -> InputDisposition {
        guard configuration.isEnabled else {
            return .pass
        }
        if let autoScroll {
            return autoScroll.allows(scroll) ? .pass : .suppress
        }
        let isThreeFingerSwipePossible = scroll.isContinuous
            && previousFrame.count == TrackpadGesture.threeSwipeUp.fingerCount
            && Self.threeFingerSwipes.contains { isAvailable($0) }
        return isThreeFingerSwipePossible ? .suppress : .pass
    }

    public mutating func cancelWindowManipulation(at timestamp: TimeInterval) -> [GestureEvent] {
        let events = settleDeadlines(at: timestamp)
        observe(timestamp)
        guard windowManipulation?.hasBegun == true else {
            return events
        }
        return events + endWindowManipulation()
    }

    public mutating func reset() -> [GestureEvent] {
        let events = endGestures()
        preprocessor = TouchPreprocessor()
        previousFrame = .empty
        touchSession = TouchSession()
        pressedButtons = []
        return events
    }

    private mutating func recognize(_ context: RecognitionContext) -> [GestureEvent] {
        guard configuration.isEnabled else {
            return []
        }
        if var session = windowManipulation {
            let step = session.step(context)
            windowManipulation = session
            if step.isFinished {
                windowManipulation = nil
                families = GestureFamilies()
                waitForLift()
            }
            return step.events
        }
        var events = continueAutoScroll(context)
        events += recognizeCharacterDrawing(context)
        if characterDrawing.isDrawing {
            guard let gesture = families.twoFixDoubleTap.step(context), isAvailable(gesture) else {
                return events
            }
            return events + emit([gesture])
        }
        guard !touchSession.isWaitingForLift else {
            return events
        }
        return events + recognizeGestures(context)
    }

    private mutating func recognizeCharacterDrawing(_ context: RecognitionContext) -> [GestureEvent] {
        let step = characterDrawing.step(context, canStart: !touchSession.isWaitingForLift)
        if step.didBegin {
            families = GestureFamilies(twoFixDoubleTap: families.twoFixDoubleTap)
            touchSession.hasRecognizedGesture = true
        }
        guard let character = step.recognizedCharacter, configuration.availableGestures.contains(.character(character)) else {
            return step.events
        }
        return step.events + [.discrete(.character(character))]
    }

    private mutating func recognizeGestures(_ context: RecognitionContext) -> [GestureEvent] {
        if let mode = families.oneFixSlide.step(context), isAvailable(.oneFixOneSlide) {
            windowManipulation = WindowManipulationSession(mode: mode)
            families = GestureFamilies()
            characterDrawing.abandonStarts()
            return endAutoScroll()
        }
        let events = startAutoScroll(context)
        var recognized = [
            families.oneFixTap.step(context),
            families.oneFixTwoSlide.step(context),
            families.twoFixDoubleTap.step(context),
            families.twoFixOneSlide.step(context),
            families.threeFingerSwipe.step(context),
            families.threeFingerPinch.step(context),
            families.fourFingerSwipe.step(context),
            families.sequentialTouch.step(context),
        ].compactMap { $0 }.filter { isAvailable($0) }
        if recognized.contains(where: { Self.threeFingerSwipes.contains($0) }) {
            recognized.removeAll { Self.threeFingerPinches.contains($0) }
        }
        if recognized.contains(where: { $0.family == .sequentialTouch }) {
            fourFingerTapDeadline = nil
        }
        let threeFingerTap = families.threeFingerTap.step(context)
        let fourFingerTap = families.fourFingerTap.step(context)
        let isTapAllowed = recognized.isEmpty && !touchSession.hasRecognizedGesture && !touchSession.hadClick
        if isTapAllowed, threeFingerTap != nil, isAvailable(.threeFingerTap) {
            recognized.append(.threeFingerTap)
        }
        if isTapAllowed, let fourFingerTap, isAvailable(.fourFingerTap) {
            if let sequentialTouch = fourFingerTap.possibleSequentialTouch, isAvailable(sequentialTouch) {
                fourFingerTapDeadline = context.timestamp + thresholds.fourFingerTapConfirmationDelay
            } else {
                recognized.append(.fourFingerTap)
            }
        }
        return events + emit(recognized)
    }

    private mutating func emit(_ gestures: [TrackpadGesture]) -> [GestureEvent] {
        if !gestures.isEmpty {
            touchSession.hasRecognizedGesture = true
        }
        return gestures.map { .discrete(.trackpad($0)) }
    }

    private mutating func startAutoScroll(_ context: RecognitionContext) -> [GestureEvent] {
        guard autoScroll == nil, let edge = AutoScrollSession.startingEdge(context), isAvailable(edge.gesture) else {
            return []
        }
        autoScroll = AutoScrollSession(context)
        touchSession.hasRecognizedGesture = true
        return [.autoScroll(.began(edge))]
    }

    private mutating func continueAutoScroll(_ context: RecognitionContext) -> [GestureEvent] {
        guard var session = autoScroll else {
            return []
        }
        let step = session.step(context)
        autoScroll = step.isFinished ? nil : session
        return step.events
    }

    private mutating func endAutoScroll() -> [GestureEvent] {
        guard autoScroll != nil else {
            return []
        }
        autoScroll = nil
        return [.autoScroll(.ended)]
    }

    private mutating func settleDeadlines(at timestamp: TimeInterval) -> [GestureEvent] {
        var events: [GestureEvent] = []
        while let deadline = nextDeadline, deadline <= timestamp {
            if deadline == fourFingerTapDeadline {
                events += settleFourFingerTap()
            } else {
                events += characterDrawing.showHint()
            }
        }
        return events
    }

    private mutating func settleFourFingerTap() -> [GestureEvent] {
        fourFingerTapDeadline = nil
        families.sequentialTouch = SequentialTouchRecognizer()
        guard configuration.isEnabled, isAvailable(.fourFingerTap) else {
            return []
        }
        return [.discrete(.trackpad(.fourFingerTap))]
    }

    private mutating func endWindowManipulation() -> [GestureEvent] {
        let hasBegun = windowManipulation?.hasBegun == true
        windowManipulation = nil
        families = GestureFamilies()
        waitForLift()
        return hasBegun ? [.windowManipulation(.ended)] : []
    }

    private mutating func endGestures() -> [GestureEvent] {
        var events: [GestureEvent] = windowManipulation?.hasBegun == true ? [.windowManipulation(.ended)] : []
        events += endAutoScroll()
        events += characterDrawing.cancel()
        windowManipulation = nil
        families = GestureFamilies()
        fourFingerTapDeadline = nil
        return events
    }

    private mutating func waitForLift() {
        touchSession.isWaitingForLift = !previousFrame.fingers.isEmpty
    }

    private mutating func observe(_ timestamp: TimeInterval) {
        latestTimestamp = max(latestTimestamp, timestamp)
    }

    private func isAvailable(_ gesture: TrackpadGesture) -> Bool {
        configuration.availableGestures.contains(.trackpad(gesture))
    }

    private static func clickGesture(fingerCount: Int) -> TrackpadGesture? {
        switch fingerCount {
        case TrackpadGesture.threeFingerClick.fingerCount:
            .threeFingerClick
        case TrackpadGesture.fourFingerClick.fingerCount:
            .fourFingerClick
        default:
            nil
        }
    }
}
