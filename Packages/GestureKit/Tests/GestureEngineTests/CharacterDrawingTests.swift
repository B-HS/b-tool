import XCTest
import GestureCore
import GestureEngine

final class CharacterDrawingTests: XCTestCase {
    private static let validatedPathPointCount = 6
    private static let hintDelay: TimeInterval = 0.3
    private static let timestampAccuracy = 1e-9
    private static let palmMajorAxis = 12.0
    private static let palmMinorAxis = 9.0
    private static let palmAngleSpread = 0.8

    func testEveryCharacterIsRecognizedFromItsIdealStroke() {
        for character in CharacterGesture.allCases {
            var harness = GestureHarness(configuration: drawingConfiguration())
            harness.script.drawWithTwoFingers(IdealStroke.shape(for: character))
            let events = harness.play()
            XCTAssertEqual(events.endedCharacter, character, "\(character)")
            XCTAssertEqual(events.last, .discrete(.character(character)), "\(character)")
        }
    }

    func testRecognitionToleratesNoiseSizeSpeedAndPosition() {
        let styles = [
            StrokeStyle(sizeMillimeters: 20),
            StrokeStyle(sizeMillimeters: 45),
            StrokeStyle(speedMillimetersPerSecond: 60),
            StrokeStyle(speedMillimetersPerSecond: 450),
            StrokeStyle(noiseMillimeters: 1, seed: 1),
            StrokeStyle(noiseMillimeters: 1, seed: 2),
            StrokeStyle(noiseMillimeters: 1, seed: 3),
            StrokeStyle(center: point(0.42, 0.6)),
        ]
        for character in CharacterGesture.allCases {
            for style in styles {
                XCTAssertEqual(recognizedCharacter(drawing: IdealStroke.shape(for: character), style: style), character, "\(character) \(style)")
            }
        }
    }

    func testNaturallyCurvedLettersAreRecognized() {
        let curved: [CharacterGesture: [TouchPoint]] = [
            .b: [point(0, 0), point(0, 1)] + Self.arc(center: point(0, 0.75), radii: point(0.45, 0.25), from: 90, to: -90)
                + Self.arc(center: point(0, 0.25), radii: point(0.55, 0.25), from: 90, to: -90),
            .c: Self.arc(center: point(0.5, 0.5), radii: point(0.45, 0.5), from: 60, to: 300),
            .d: [point(0, 0), point(0, 1)] + Self.arc(center: point(0, 0.5), radii: point(0.6, 0.5), from: 90, to: -90),
            .e: Self.arc(center: point(0.5, 0.75), radii: point(0.4, 0.25), from: 30, to: 250)
                + Self.arc(center: point(0.5, 0.25), radii: point(0.45, 0.25), from: 110, to: 330),
            .g: Self.arc(center: point(0.5, 0.5), radii: point(0.45, 0.5), from: 60, to: 340) + [point(0.95, 0.45), point(0.6, 0.45)],
            .j: [point(0.6, 1)] + Self.arc(center: point(0.3, 0.3), radii: point(0.3, 0.3), from: 0, to: -160),
            .o: Self.arc(center: point(0.5, 0.5), radii: point(0.45, 0.5), from: 90, to: 450),
            .p: [point(0, 0), point(0, 1)] + Self.arc(center: point(0, 0.75), radii: point(0.5, 0.25), from: 90, to: -90),
            .q: Self.arc(center: point(0.5, 0.5), radii: point(0.45, 0.5), from: 90, to: 450) + [point(1, 0.2)],
            .r: [point(0, 0), point(0, 1)] + Self.arc(center: point(0, 0.75), radii: point(0.5, 0.25), from: 90, to: -90) + [point(0.55, 0)],
            .s: Self.arc(center: point(0.45, 0.75), radii: point(0.4, 0.25), from: 20, to: 270)
                + Self.arc(center: point(0.45, 0.25), radii: point(0.4, 0.25), from: 90, to: -160),
            .u: [point(0, 1)] + Self.arc(center: point(0.3, 0.3), radii: point(0.3, 0.3), from: 180, to: 360) + [point(0.6, 1)],
        ]
        for (character, shape) in curved.sorted(by: { $0.key.rawValue < $1.key.rawValue }) {
            for seed: UInt64 in 1...3 {
                let style = StrokeStyle(noiseMillimeters: 1, seed: seed)
                XCTAssertEqual(recognizedCharacter(drawing: shape, style: style), character, "\(character) seed \(seed)")
            }
        }
    }

    func testConfusablePairsAreDistinguished() {
        let pairs: [(CharacterGesture, CharacterGesture)] = [
            (.d, .p), (.o, .g), (.o, .q), (.b, .h), (.y, .j), (.b, .r), (.p, .r), (.c, .e), (.c, .g), (.u, .v),
            (.v, .y), (.m, .w), (.m, .n), (.n, .h), (.k, .x), (.z, .s), (.t, .rightUp), (.f, .upLeft),
            (.l, .upRight), (.up, .slashUp), (.down, .backslashDown), (.left, .leftRight), (.right, .rightLeft),
            (.leftUp, .upLeft), (.rightUp, .upRight), (.slashUp, .backslashUp), (.slashDown, .backslashDown),
        ]
        for (first, second) in pairs {
            for seed: UInt64 in 1...3 {
                let style = StrokeStyle(noiseMillimeters: 0.6, seed: seed)
                XCTAssertEqual(recognizedCharacter(drawing: IdealStroke.shape(for: first), style: style), first, "\(first) vs \(second)")
                XCTAssertEqual(recognizedCharacter(drawing: IdealStroke.shape(for: second), style: style), second, "\(second) vs \(first)")
            }
        }
    }

    func testShortHooksDoNotTurnStraightStrokesIntoCorners() {
        XCTAssertEqual(recognizedCharacter(drawing: [point(0, 1), point(1, 1), point(1, 0.88)]), .right)
        XCTAssertEqual(recognizedCharacter(drawing: [point(0, 1), point(0, 0), point(0.12, 0)]), .down)
        XCTAssertEqual(recognizedCharacter(drawing: [point(1, 0), point(0, 0), point(0.12, 0.02)]), .left)
        XCTAssertEqual(recognizedCharacter(drawing: [point(0.2, 1), point(0.2, 0), point(0.1, 0.03)]), .down)
        XCTAssertEqual(recognizedCharacter(drawing: [point(0, 0), point(0, 1), point(0.12, 1)]), .up)
        XCTAssertEqual(recognizedCharacter(drawing: [point(1, 0), point(0, 0), point(0, 0.12)]), .left)
    }

    func testScribblesEndWithoutCharacterOrAction() {
        let twoCircles = (0...64).map { step in
            let angle = Double(step) / 32 * .pi * 2 + .pi / 2
            return point(0.5 + 0.45 * cos(angle), 0.5 + 0.5 * sin(angle))
        }
        let zigzag = (0...8).map { point(Double($0) * 0.12, $0.isMultiple(of: 2) ? 0 : 1) }
        for scribble in [twoCircles, zigzag] {
            var harness = GestureHarness(configuration: drawingConfiguration())
            harness.script.drawWithTwoFingers(scribble)
            let events = harness.play()
            XCTAssertEqual(events.characterDrawingEvents.last, .ended(nil))
            XCTAssertEqual(events.count, events.characterDrawingEvents.count)
        }
    }

    func testDrawingEventsArriveInContractOrder() throws {
        var harness = GestureHarness(configuration: drawingConfiguration())
        harness.script.drawWithTwoFingers(IdealStroke.shape(for: .z))
        let firstContacts = try XCTUnwrap(harness.script.frames.first?.contacts)
        let events = harness.play()
        let drawing = events.characterDrawingEvents
        guard case .began(.twoFinger, let path) = drawing.first else {
            return XCTFail("Expected two-finger began first, got \(String(describing: drawing.first))")
        }
        XCTAssertEqual(path.count, Self.validatedPathPointCount)
        XCTAssertEqual(path[0].x, (firstContacts[0].position.x + firstContacts[1].position.x) / 2, accuracy: Self.timestampAccuracy)
        XCTAssertEqual(path[0].y, (firstContacts[0].position.y + firstContacts[1].position.y) / 2, accuracy: Self.timestampAccuracy)
        XCTAssertTrue(drawing.dropFirst().dropLast().allSatisfy { event in
            if case .extended = event { true } else { false }
        })
        XCTAssertEqual(drawing.last, .ended(.z))
        XCTAssertEqual(events.last, .discrete(.character(.z)))
        XCTAssertEqual(events.count, drawing.count + 1)
    }

    func testHintAppearsAfterPauseAndClearsOnMovement() throws {
        var harness = GestureHarness(configuration: drawingConfiguration())
        harness.script.drawWithTwoFingers(IdealStroke.shape(for: .l), liftsAtEnd: false)
        XCTAssertFalse(harness.play().characterDrawingEvents.contains(.hinted(.l)))
        harness.script.hold(for: 0.4)
        XCTAssertEqual(harness.play().characterDrawingEvents, [.hinted(.l)])

        let contacts = try XCTUnwrap(harness.script.frames.last?.contacts)
        harness.script.move(
            Dictionary(uniqueKeysWithValues: contacts.map { ($0.id, point($0.position.x + 0.05, $0.position.y)) }),
            over: 0.05
        )
        let moved = harness.play().characterDrawingEvents
        XCTAssertEqual(moved.first, .hintCleared)
        XCTAssertEqual(moved.filter { $0 == .hintCleared }.count, 1)
        guard moved.count > 1, case .extended = moved[1] else {
            return XCTFail("Expected an extension after the cleared hint, got \(moved)")
        }
        harness.script.liftAll()
        XCTAssertEqual(harness.play().endedCharacter, .l)
    }

    func testHintDeadlineSettlesThroughAdvance() throws {
        var harness = GestureHarness(configuration: drawingConfiguration())
        harness.script.drawWithTwoFingers(IdealStroke.shape(for: .l), liftsAtEnd: false)
        _ = harness.play()
        let deadline = try XCTUnwrap(harness.recognizer.nextDeadline)
        XCTAssertGreaterThan(deadline, harness.lastFrameTime)
        XCTAssertLessThanOrEqual(deadline - harness.lastFrameTime, Self.hintDelay + Self.timestampAccuracy)
        XCTAssertEqual(harness.recognizer.advance(to: deadline - 0.01), [])
        XCTAssertEqual(harness.recognizer.advance(to: deadline), [.characterDrawing(.hinted(.l))])
        XCTAssertNil(harness.recognizer.nextDeadline)
    }

    func testThirdFingerCancelsDrawingWithoutAction() {
        var harness = GestureHarness(configuration: drawingConfiguration())
        harness.script.drawWithTwoFingers(IdealStroke.shape(for: .l), liftsAtEnd: false)
        _ = harness.play()
        harness.script.touchDown(3, at: point(0.5, 0.25))
        harness.script.liftAll()
        let events = harness.play()
        XCTAssertEqual(events.characterDrawingEvents, [.cancelled])
        XCTAssertFalse(events.contains(.discrete(.character(.l))))
    }

    func testClickCancelsVisibleDrawingButPassesBeforeValidation() {
        var harness = GestureHarness(configuration: drawingConfiguration())
        harness.script.drawWithTwoFingers(IdealStroke.shape(for: .l), liftsAtEnd: false)
        _ = harness.play()
        XCTAssertEqual(harness.click(), ClickAssessment(disposition: .suppress, clickGesture: nil, events: [.characterDrawing(.cancelled)]))
        XCTAssertEqual(harness.release(), [])
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])

        harness.script.touchDown([1: point(0.3, 0.6), 2: point(0.7, 0.6)])
        XCTAssertEqual(harness.play(), [])
        XCTAssertEqual(harness.click(.right), .pass)
        XCTAssertEqual(harness.release(.right), [])
        harness.script.move([1: point(0.3, 0.3), 2: point(0.7, 0.3)], over: 0.2)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])
    }

    func testConfigureEndsDrawingOnlyWhenRecognitionOrItsMethodTurnsOff() {
        XCTAssertEqual(reconfigureWhileDrawing(drawingConfiguration(excluding: [.leftSideScroll])), [])
        XCTAssertEqual(reconfigureWhileDrawing(drawingConfiguration(oneFinger: true)), [])
        XCTAssertEqual(reconfigureWhileDrawing(drawingConfiguration(twoFinger: false)), [.characterDrawing(.cancelled)])
        XCTAssertEqual(reconfigureWhileDrawing(makeConfiguration()), [.characterDrawing(.cancelled)])
        XCTAssertEqual(
            reconfigureWhileDrawing(makeConfiguration(
                characterRecognition: CharacterRecognitionSettings(isEnabled: true),
                isEnabled: false
            )),
            [.characterDrawing(.cancelled)]
        )
        var harness = GestureHarness(configuration: drawingConfiguration())
        harness.script.drawWithTwoFingers(IdealStroke.shape(for: .l), liftsAtEnd: false)
        _ = harness.play()
        XCTAssertEqual(harness.recognizer.reset(), [.characterDrawing(.cancelled)])
        XCTAssertEqual(harness.recognizer.reset(), [])
    }

    func testDrawingWaitsForAllFingersToLiftAfterReenabling() {
        var harness = GestureHarness(configuration: drawingConfiguration())
        harness.script.touchDown(1, at: point(0.3, 0.6))
        _ = harness.play()
        XCTAssertEqual(harness.recognizer.configure(makeConfiguration(isEnabled: false)), [])
        XCTAssertEqual(harness.recognizer.configure(drawingConfiguration()), [])
        harness.script.touchDown(2, at: point(0.7, 0.6))
        harness.script.move([1: point(0.3, 0.3), 2: point(0.7, 0.3)], over: 0.2)
        harness.script.liftAll()
        XCTAssertEqual(harness.play(), [])

        harness.script.drawWithTwoFingers(IdealStroke.shape(for: .l))
        XCTAssertEqual(harness.play().endedCharacter, .l)
    }

    func testUnboundCharacterEndsWithoutAction() {
        let configuration = GestureRecognizerConfiguration(
            isEnabled: true,
            parameters: .defaults,
            characterRecognition: CharacterRecognitionSettings(isEnabled: true),
            availableGestures: Set(GestureID.allCases).subtracting([.character(.l)])
        )
        var harness = GestureHarness(configuration: configuration)
        harness.script.drawWithTwoFingers(IdealStroke.shape(for: .l))
        let events = harness.play()
        XCTAssertEqual(events.endedCharacter, .l)
        XCTAssertEqual(events.count, events.characterDrawingEvents.count)
    }

    func testLeftHandedModeDrawsInSurfaceCoordinates() {
        let leftHanded = makeConfiguration(
            parameters: RecognitionParameters(handedness: .left),
            characterRecognition: CharacterRecognitionSettings(isEnabled: true)
        )
        var harness = GestureHarness(configuration: leftHanded)
        harness.script.drawWithTwoFingers(IdealStroke.shape(for: .l))
        XCTAssertEqual(harness.play().endedCharacter, .l)
    }

    func testTwoFingerDrawingStartConditions() {
        XCTAssertTrue(beginsDrawing([1: point(0.3, 0.6), 2: point(0.7, 0.6)]))
        XCTAssertFalse(beginsDrawing([1: point(0.35, 0.6), 2: point(0.65, 0.6)]))
        XCTAssertFalse(beginsDrawing([1: point(0.1, 0.6), 2: point(0.8, 0.6)]))
        XCTAssertFalse(beginsDrawing([1: point(0.3, 0.25), 2: point(0.7, 0.88)]))
        XCTAssertFalse(beginsDrawing([1: point(0.3, 0.12), 2: point(0.7, 0.3)]))
        XCTAssertFalse(beginsDrawing([1: point(0.3, 0.6), 2: point(0.7, 0.6)], pressingButton: true))
        XCTAssertFalse(beginsDrawing([1: point(0.3, 0.6), 2: point(0.7, 0.6)], configuration: drawingConfiguration(twoFinger: false)))
        XCTAssertFalse(beginsDrawing([1: point(0.3, 0.6), 2: point(0.7, 0.6)], configuration: makeConfiguration()))
        let narrowHand = makeConfiguration(
            parameters: RecognitionParameters(indexRingDistance: 0.2),
            characterRecognition: CharacterRecognitionSettings(isEnabled: true)
        )
        XCTAssertTrue(beginsDrawing([1: point(0.35, 0.6), 2: point(0.65, 0.6)], configuration: narrowHand))
    }

    func testPalmPairDoesNotStartDrawing() {
        XCTAssertFalse(beginsDrawing(palmAngles: (0, Self.palmAngleSpread), majorAxis: Self.palmMajorAxis))
        XCTAssertTrue(beginsDrawing(palmAngles: (0, 0), majorAxis: Self.palmMajorAxis))
        XCTAssertTrue(beginsDrawing(palmAngles: (0, Self.palmAngleSpread), majorAxis: 0))
    }

    func testValidationRejectsOneStillFingerAndChangingSpread() {
        var oneFinger = GestureHarness(configuration: drawingConfiguration())
        oneFinger.script.touchDown([1: point(0.3, 0.6), 2: point(0.7, 0.6)])
        oneFinger.script.move(2, to: point(0.7, 0.3), over: 0.2)
        oneFinger.script.liftAll()
        XCTAssertEqual(oneFinger.play().characterDrawingEvents, [])

        var spreading = GestureHarness(configuration: drawingConfiguration())
        spreading.script.touchDown([1: point(0.3, 0.6), 2: point(0.7, 0.6)])
        spreading.script.move([1: point(0.15, 0.5), 2: point(0.85, 0.5)], over: 0.2)
        spreading.script.liftAll()
        XCTAssertEqual(spreading.play().characterDrawingEvents, [])

        var parallel = GestureHarness(configuration: drawingConfiguration())
        parallel.script.touchDown([1: point(0.3, 0.6), 2: point(0.7, 0.6)])
        parallel.script.move([1: point(0.3, 0.5), 2: point(0.7, 0.5)], over: 0.2)
        parallel.script.liftAll()
        XCTAssertTrue(parallel.play().characterDrawingEvents.contains(where: Self.isBegan))
    }

    func testOneFingerDrawingBeginsWhenTheSecondFingerLifts() {
        var harness = GestureHarness(configuration: drawingConfiguration(oneFinger: true))
        let shape = IdealStroke.shape(for: .l)
        let start = harness.script.surfacePath(shape, style: .standard)[0]
        harness.script.touchDown(1, at: start)
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(start.x + 0.4, start.y))
        harness.script.hold(for: 0.05)
        harness.script.lift(2)
        XCTAssertEqual(harness.play(), [])

        harness.script.hold(for: harness.script.frameInterval)
        XCTAssertEqual(harness.play(), [
            .characterDrawing(.began(.oneFinger, path: [])),
            .characterDrawing(.extended(start)),
        ])
        harness.script.trace(1, along: shape)
        harness.script.liftAll()
        let events = harness.play()
        XCTAssertEqual(events.endedCharacter, .l)
        XCTAssertEqual(events.last, .discrete(.character(.l)))
    }

    func testOneFingerDrawingStartsFromWhicheverFingerRemains() {
        var harness = GestureHarness(configuration: drawingConfiguration(oneFinger: true))
        harness.script.touchDown(1, at: point(0.3, 0.6))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(0.7, 0.6))
        harness.script.hold(for: 0.05)
        harness.script.lift(1)
        harness.script.hold(for: harness.script.frameInterval)
        XCTAssertEqual(harness.play().characterDrawingEvents, [.began(.oneFinger, path: []), .extended(point(0.7, 0.6))])
    }

    func testOneFingerDrawingStartConditions() {
        XCTAssertTrue(beginsOneFingerDrawing())
        XCTAssertFalse(beginsOneFingerDrawing(secondFingerAt: point(0.5, 0.6)))
        XCTAssertFalse(beginsOneFingerDrawing(secondFingerAt: point(0.7, 0.05)))
        XCTAssertFalse(beginsOneFingerDrawing(holding: 0.3))
        XCTAssertFalse(beginsOneFingerDrawing(secondFingerMovesTo: point(0.7, 0.66)))
        XCTAssertFalse(beginsOneFingerDrawing(pressingButton: true))
        XCTAssertFalse(beginsOneFingerDrawing(configuration: drawingConfiguration()))
        XCTAssertFalse(beginsOneFingerDrawing(secondFingerSize: 0.3))
    }

    func testSecondFingerCancelsOneFingerDrawing() {
        var harness = GestureHarness(configuration: drawingConfiguration(oneFinger: true))
        harness.script.touchDown(1, at: point(0.3, 0.6))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: point(0.7, 0.6))
        harness.script.hold(for: 0.05)
        harness.script.lift(2)
        harness.script.hold(for: harness.script.frameInterval)
        harness.script.move(1, to: point(0.3, 0.4), over: 0.1)
        harness.script.touchDown(3, at: point(0.6, 0.5))
        harness.script.liftAll()
        let drawing = harness.play().characterDrawingEvents
        XCTAssertEqual(drawing.first, .began(.oneFinger, path: []))
        XCTAssertEqual(drawing.last, .cancelled)
        XCTAssertFalse(drawing.contains { event in
            if case .ended = event { true } else { false }
        })
    }

    private func reconfigureWhileDrawing(_ configuration: GestureRecognizerConfiguration) -> [GestureEvent] {
        var harness = GestureHarness(configuration: drawingConfiguration())
        harness.script.drawWithTwoFingers(IdealStroke.shape(for: .l), liftsAtEnd: false)
        _ = harness.play()
        return harness.recognizer.configure(configuration)
    }

    private func beginsDrawing(
        _ fingers: [Int: TouchPoint],
        pressingButton: Bool = false,
        configuration: GestureRecognizerConfiguration = drawingConfiguration()
    ) -> Bool {
        var harness = GestureHarness(configuration: configuration)
        harness.script.touchDown(fingers)
        _ = harness.play()
        if pressingButton {
            _ = harness.click()
        }
        harness.script.move(fingers.mapValues { point($0.x + 0.15, $0.y) }, over: 0.2)
        harness.script.liftAll()
        return harness.play().characterDrawingEvents.contains(where: Self.isBegan)
    }

    private func beginsDrawing(palmAngles angles: (Double, Double), majorAxis: Double) -> Bool {
        var harness = GestureHarness(configuration: drawingConfiguration())
        harness.script.touchDown(1, at: point(0.3, 0.6), majorAxis: majorAxis, minorAxis: Self.palmMinorAxis, angle: angles.0)
        harness.script.touchDown(2, at: point(0.7, 0.6), majorAxis: majorAxis, minorAxis: Self.palmMinorAxis, angle: angles.1)
        harness.script.move([1: point(0.45, 0.6), 2: point(0.85, 0.6)], over: 0.2)
        harness.script.liftAll()
        return harness.play().characterDrawingEvents.contains(where: Self.isBegan)
    }

    private func beginsOneFingerDrawing(
        secondFingerAt secondPosition: TouchPoint = point(0.7, 0.6),
        secondFingerSize: Double = TouchFrameScript.defaultContactSize,
        holding duration: TimeInterval = 0.05,
        secondFingerMovesTo target: TouchPoint? = nil,
        pressingButton: Bool = false,
        configuration: GestureRecognizerConfiguration = drawingConfiguration(oneFinger: true)
    ) -> Bool {
        var harness = GestureHarness(configuration: configuration)
        harness.script.touchDown(1, at: point(0.3, 0.6))
        harness.script.hold(for: 0.1)
        harness.script.touchDown(2, at: secondPosition, size: secondFingerSize)
        _ = harness.play()
        if pressingButton {
            _ = harness.click()
        }
        if let target {
            harness.script.move(2, to: target, over: duration)
        } else {
            harness.script.hold(for: duration)
        }
        harness.script.lift(2)
        harness.script.hold(for: 0.05)
        harness.script.liftAll()
        return harness.play().characterDrawingEvents.contains(where: Self.isBegan)
    }

    private static func isBegan(_ event: CharacterDrawingEvent) -> Bool {
        if case .began = event {
            return true
        }
        return false
    }

    private static func arc(center: TouchPoint, radii: TouchPoint, from start: Double, to end: Double) -> [TouchPoint] {
        let steps = 16
        return (0...steps).map { step in
            let angle = (start + (end - start) * Double(step) / Double(steps)) * .pi / 180
            return point(center.x + radii.x * cos(angle), center.y + radii.y * sin(angle))
        }
    }
}
