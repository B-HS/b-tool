import XCTest
import GestureCore
import GestureEngine

final class RecognizerInvariantTests: XCTestCase {
    private static let seeds: ClosedRange<UInt64> = 1...24
    private static let gestureSnippetCount = 30

    func testRandomizedInputKeepsContractInvariants() {
        for seed in Self.seeds {
            var replay = InvariantReplay(seed: seed)
            replay.run(frames: Self.makeFrames(seed: seed))
            XCTAssertEqual(replay.violations, [], "seed \(seed)")
        }
    }

    func testSameInputProducesSameOutput() {
        for seed in Self.seeds {
            let frames = Self.makeFrames(seed: seed)
            var first = InvariantReplay(seed: seed)
            first.run(frames: frames)
            var second = InvariantReplay(seed: seed)
            second.run(frames: frames)
            XCTAssertEqual(first.output, second.output, "seed \(seed)")
        }
    }

    func testRandomizedInputCoversEveryContinuousGesture() {
        var began: Set<String> = []
        for seed in Self.seeds {
            var replay = InvariantReplay(seed: seed)
            replay.run(frames: Self.makeFrames(seed: seed))
            began.formUnion(replay.beganKinds)
        }
        XCTAssertEqual(began, ["windowManipulation", "autoScroll", "characterDrawing"])
    }

    private static func makeFrames(seed: UInt64) -> [TouchFrame] {
        var random = SeededNoise(seed: seed)
        var script = TouchFrameScript()
        for _ in 0..<gestureSnippetCount {
            script.perform(GestureSnippet.random(&random), random: &random)
            script.wait(random.unit() * 0.3)
        }
        return script.frames
    }
}

private enum GestureSnippet: CaseIterable {
    case windowManipulation
    case sideScroll
    case twoFingerDrawing
    case oneFingerDrawing
    case sequentialTouch
    case threeFingers
    case oneFixTap
    case randomFingers

    static func random(_ random: inout SeededNoise) -> GestureSnippet {
        allCases[random.index(below: allCases.count)]
    }
}

private extension SeededNoise {
    mutating func unit() -> Double {
        (next(amplitude: 1) + 1) / 2
    }

    mutating func index(below count: Int) -> Int {
        min(count - 1, Int(unit() * Double(count)))
    }

    mutating func chance(_ probability: Double) -> Bool {
        unit() < probability
    }

    mutating func position() -> TouchPoint {
        point(0.15 + unit() * 0.7, 0.2 + unit() * 0.6)
    }
}

private extension TouchFrameScript {
    mutating func perform(_ snippet: GestureSnippet, random: inout SeededNoise) {
        switch snippet {
        case .windowManipulation:
            touchDown(1, at: point(0.4, 0.5))
            hold(for: 0.1)
            touchDown(2, at: point(0.5, 0.5))
            move(2, to: point(0.5, random.chance(0.5) ? 0.35 : 0.65), over: 0.1)
            lift(2)
            move(1, to: random.position(), over: random.unit() * 0.3)
            if random.chance(0.5) {
                touchDown(3, at: point(0.55, 0.55))
                hold(for: 0.05)
                lift(3)
                hold(for: 0.02)
            }
            liftAll()
            if random.chance(0.6) {
                wait(0.1)
                touchDown(1, at: random.position())
                hold(for: 0.05)
                liftAll()
            }
        case .sideScroll:
            let x = random.chance(0.5) ? 0.03 : 0.96
            touchDown([1: point(x, 0.5), 2: point(x + 0.01, 0.6)])
            move([1: point(x, 0.5 + random.next(amplitude: 0.3)), 2: point(x + 0.01, 0.6 + random.next(amplitude: 0.3))], over: 0.3)
            hold(for: random.unit() * 0.1)
            liftAll()
        case .twoFingerDrawing:
            let character = CharacterGesture.allCases[random.index(below: CharacterGesture.allCases.count)]
            drawWithTwoFingers(IdealStroke.shape(for: character), liftsAtEnd: false)
            hold(for: random.unit() * 0.4)
            liftAll()
        case .oneFingerDrawing:
            touchDown(1, at: point(0.3, 0.5))
            hold(for: 0.1)
            touchDown(2, at: point(0.7, 0.5))
            hold(for: 0.05)
            lift(2)
            move(1, to: random.position(), over: 0.2)
            hold(for: random.unit() * 0.4)
            liftAll()
        case .sequentialTouch:
            for id in 1...4 {
                touchDown(id, at: point(0.3 + Double(id) * 0.1, 0.5))
                hold(for: 0.03)
            }
            liftAll()
        case .threeFingers:
            let fingers = [1: point(0.4, 0.5), 2: point(0.5, 0.55), 3: point(0.6, 0.5)]
            touchDown(fingers)
            move(fingers.mapValues { point($0.x + random.next(amplitude: 0.2), $0.y + random.next(amplitude: 0.2)) }, over: 0.15)
            liftAll()
        case .oneFixTap:
            touchDown(1, at: point(0.4, 0.5))
            hold(for: 0.1)
            touchDown(2, at: point(0.4 + random.next(amplitude: 0.2), 0.5))
            hold(for: 0.05)
            lift(2)
            hold(for: 0.03)
            liftAll()
        case .randomFingers:
            let count = 1 + random.index(below: 5)
            var fingers: [Int: TouchPoint] = [:]
            for id in 1...count {
                fingers[id] = random.position()
            }
            for (id, position) in fingers.sorted(by: { $0.key < $1.key }) {
                touchDown(id, at: position)
            }
            move(fingers.mapValues { _ in random.position() }, over: random.unit() * 0.3)
            for id in fingers.keys.sorted() where random.chance(0.5) && activeFingerIDs.count > 1 {
                lift(id)
                hold(for: random.unit() * 0.05)
            }
            liftAll()
        }
    }
}

private struct InvariantReplay {
    enum Output: Equatable {
        case events([GestureEvent])
        case click(ClickAssessment)
        case scroll(InputDisposition)
        case deadline(TimeInterval?)
    }

    private(set) var output: [Output] = []
    private(set) var violations: [String] = []
    private(set) var beganKinds: Set<String> = []
    private var random: SeededNoise
    private var recognizer: TrackpadGestureRecognizer
    private var latestTimestamp = -TimeInterval.infinity
    private var isWindowManipulationActive = false
    private var isAutoScrollActive = false
    private var isDrawingActive = false
    private var isButtonDown = false

    init(seed: UInt64) {
        random = SeededNoise(seed: seed &* 31)
        recognizer = TrackpadGestureRecognizer(configuration: drawingConfiguration(oneFinger: true))
    }

    mutating func run(frames: [TouchFrame]) {
        for frame in frames {
            settleTimer(before: frame.timestamp)
            injectCalls(at: frame.timestamp)
            observe(frame.timestamp)
            record(recognizer.process(frame), context: "frame \(frame.sequenceNumber)")
        }
    }

    private mutating func settleTimer(before timestamp: TimeInterval) {
        while let deadline = recognizer.nextDeadline, deadline < timestamp {
            observe(deadline)
            record(recognizer.advance(to: deadline), context: "advance")
        }
    }

    private mutating func injectCalls(at timestamp: TimeInterval) {
        if random.chance(0.05) {
            let before = recognizer.nextDeadline
            if !recognizer.advance(to: latestTimestamp).isEmpty || recognizer.nextDeadline != before {
                violations.append("advance to latest timestamp changed state")
            }
        }
        if random.chance(0.04) {
            output.append(.scroll(recognizer.assessScroll(ScrollSample(
                timestamp: timestamp,
                verticalDelta: random.next(amplitude: 5),
                horizontalDelta: 0,
                isContinuous: true
            ))))
        }
        if random.chance(0.02) {
            observe(timestamp)
            toggleButton(at: timestamp)
        }
        if random.chance(0.01) {
            observe(timestamp)
            record(recognizer.cancelWindowManipulation(at: timestamp), context: "cancel")
            expect(!isWindowManipulationActive, "window manipulation survived cancel")
        }
        if random.chance(0.006) {
            record(recognizer.configure(randomConfiguration()), context: "configure")
            if !recognizer.configuration.isEnabled {
                expect(!isWindowManipulationActive && !isAutoScrollActive && !isDrawingActive, "disabling left a gesture running")
            }
        }
        if random.chance(0.003) {
            record(recognizer.reset(), context: "reset")
            isButtonDown = false
            expect(!isWindowManipulationActive && !isAutoScrollActive && !isDrawingActive, "reset left a gesture running")
        }
    }

    private mutating func toggleButton(at timestamp: TimeInterval) {
        let click = PhysicalClick(button: .left, timestamp: timestamp)
        guard !isButtonDown else {
            isButtonDown = false
            record(recognizer.buttonUp(click), context: "button up")
            return
        }
        isButtonDown = true
        let wasManipulating = isWindowManipulationActive
        let wasDrawing = isDrawingActive
        let assessment = recognizer.buttonDown(click)
        output.append(.click(assessment))
        record(assessment.events, context: "button down")
        if wasManipulating || wasDrawing {
            expect(assessment.disposition == .suppress, "click during window manipulation or drawing passed")
        }
        expect(!isWindowManipulationActive && !isDrawingActive, "click left window manipulation or drawing running")
    }

    private mutating func randomConfiguration() -> GestureRecognizerConfiguration {
        let excluded = Set(TrackpadGesture.allCases.filter { _ in random.chance(0.2) })
        return makeConfiguration(
            excluding: excluded,
            parameters: RecognitionParameters(handedness: random.chance(0.2) ? .left : .right),
            characterRecognition: CharacterRecognitionSettings(
                isEnabled: random.chance(0.8),
                isOneFingerDrawingEnabled: random.chance(0.6),
                isTwoFingerDrawingEnabled: random.chance(0.8)
            ),
            isEnabled: random.chance(0.85)
        )
    }

    private mutating func observe(_ timestamp: TimeInterval) {
        latestTimestamp = max(latestTimestamp, timestamp)
    }

    private mutating func record(_ events: [GestureEvent], context: String) {
        output.append(.events(events))
        output.append(.deadline(recognizer.nextDeadline))
        if let deadline = recognizer.nextDeadline {
            expect(deadline > latestTimestamp, "\(context): deadline \(deadline) not after \(latestTimestamp)")
        }
        for (index, event) in events.enumerated() {
            check(event, previous: index > 0 ? events[index - 1] : nil, context: context)
        }
    }

    private mutating func check(_ event: GestureEvent, previous: GestureEvent?, context: String) {
        switch event {
        case .discrete(let gesture):
            expect(recognizer.configuration.availableGestures.contains(gesture), "\(context): unavailable \(gesture)")
            expect(gesture != .trackpad(.threeFingerClick) && gesture != .trackpad(.fourFingerClick), "\(context): click as event")
            if case .character(let character) = gesture {
                expect(previous == .characterDrawing(.ended(character)), "\(context): character without ended")
            }
        case .windowManipulation(.began):
            expect(!isWindowManipulationActive, "\(context): window manipulation began twice")
            isWindowManipulationActive = true
            beganKinds.insert("windowManipulation")
        case .windowManipulation(.modeChanged):
            expect(isWindowManipulationActive, "\(context): mode change without began")
        case .windowManipulation(.ended):
            expect(isWindowManipulationActive, "\(context): window manipulation ended without began")
            isWindowManipulationActive = false
        case .autoScroll(.began):
            expect(!isAutoScrollActive, "\(context): auto scroll began twice")
            isAutoScrollActive = true
            beganKinds.insert("autoScroll")
        case .autoScroll(.changed):
            expect(isAutoScrollActive, "\(context): auto scroll changed without began")
        case .autoScroll(.ended):
            expect(isAutoScrollActive, "\(context): auto scroll ended without began")
            isAutoScrollActive = false
        case .characterDrawing(.began):
            expect(!isDrawingActive, "\(context): drawing began twice")
            isDrawingActive = true
            beganKinds.insert("characterDrawing")
        case .characterDrawing(.extended), .characterDrawing(.hinted), .characterDrawing(.hintCleared):
            expect(isDrawingActive, "\(context): drawing update without began")
        case .characterDrawing(.ended), .characterDrawing(.cancelled):
            expect(isDrawingActive, "\(context): drawing finished without began")
            isDrawingActive = false
        }
    }

    private mutating func expect(_ condition: Bool, _ message: String) {
        if !condition {
            violations.append(message)
        }
    }
}
