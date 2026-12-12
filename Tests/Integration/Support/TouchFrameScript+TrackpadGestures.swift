import Foundation
import GestureCore
import GestureEngine

extension TouchPoint {
    static func at(_ x: Double, _ y: Double) -> TouchPoint {
        TouchPoint(x: x, y: y)
    }
}

extension TouchFrameScript {
    static let threeFingers: [Int: TouchPoint] = [1: .at(0.4, 0.5), 2: .at(0.5, 0.52), 3: .at(0.6, 0.5)]
    static let leftEdgeFingers: [Int: TouchPoint] = [1: .at(0.04, 0.4), 2: .at(0.05, 0.6)]
    static let drawingStart = TouchPoint.at(0.3, 0.3)
    static let fingersFromIndexToPinky: [(id: Int, position: TouchPoint)] = [
        (1, .at(0.3, 0.5)),
        (2, .at(0.4, 0.55)),
        (3, .at(0.5, 0.56)),
        (4, .at(0.6, 0.5)),
    ]
    private static let drawingPartner = TouchPoint.at(0.7, 0.3)
    private static let restingFinger = TouchPoint.at(0.4, 0.5)
    private static let twoSlideFixedFinger = TouchPoint.at(0.3, 0.5)
    private static let twoSlideFingers: [Int: TouchPoint] = [2: .at(0.45, 0.55), 3: .at(0.55, 0.55)]
    private static let twoFixRestingFingers: [Int: TouchPoint] = [2: .at(0.5, 0.5), 3: .at(0.6, 0.5)]
    private static let twoFixIndexFinger = TouchPoint.at(0.38, 0.5)
    private static let restDuration: TimeInterval = 0.1
    private static let tapHoldDuration: TimeInterval = 0.05
    private static let settleDuration: TimeInterval = 0.016
    private static let slideDuration: TimeInterval = 0.1
    private static let sequentialLandingGap: TimeInterval = 0.05
    private static let strokeLength = 0.35
    private static let strokeDuration: TimeInterval = 0.2

    mutating func oneFixTap(tappingAt tapping: TouchPoint) {
        touchDown(1, at: Self.restingFinger)
        hold(for: Self.restDuration - frameInterval)
        tap(2, at: tapping)
        liftAll()
    }

    mutating func tap(_ id: Int, at position: TouchPoint) {
        touchDown(id, at: position)
        hold(for: Self.tapHoldDuration)
        lift(id)
        hold(for: Self.settleDuration)
    }

    mutating func enterWindowManipulation(slidingDown: Bool = true) {
        touchDown(1, at: Self.restingFinger)
        hold(for: Self.restDuration)
        touchDown(2, at: .at(0.5, 0.5))
        move(2, to: .at(0.5, slidingDown ? 0.35 : 0.65), over: Self.slideDuration)
    }

    mutating func liftSlidingFinger() {
        lift(2)
        hold(for: Self.settleDuration)
    }

    mutating func placeTwoSlideFingers() {
        touchDown(1, at: Self.twoSlideFixedFinger)
        hold(for: Self.restDuration)
        touchDown(Self.twoSlideFingers)
        hold(for: 0.03)
    }

    mutating func slideTwoFingersDown() {
        move(Self.twoSlideFingers.mapValues { .at($0.x, $0.y - 0.15) }, over: Self.slideDuration)
    }

    mutating func twoFixIndexDoubleTap() {
        touchDown(Self.twoFixRestingFingers)
        hold(for: 0.3)
        touchDown(1, at: Self.twoFixIndexFinger)
        hold(for: Self.tapHoldDuration)
        lift(1)
        hold(for: Self.tapHoldDuration)
        tap(1, at: Self.twoFixIndexFinger)
        liftAll()
    }

    mutating func threeFingerTap() {
        touchDown(Self.threeFingers)
        hold(for: Self.tapHoldDuration)
        liftAll()
    }

    mutating func drawUpwardStrokeWithTwoFingers(liftsAtEnd: Bool = true) {
        let fingers = [1: Self.drawingStart, 2: Self.drawingPartner]
        touchDown(fingers)
        move(fingers.mapValues { .at($0.x, $0.y + Self.strokeLength) }, over: Self.strokeDuration)
        if liftsAtEnd {
            liftAll()
        }
    }

    mutating func startOneFingerDrawing() {
        touchDown(1, at: Self.drawingStart)
        hold(for: Self.restDuration)
        touchDown(2, at: Self.drawingPartner)
        hold(for: Self.tapHoldDuration)
        lift(2)
        hold(for: frameInterval)
    }

    mutating func drawUpwardStrokeWithOneFinger() {
        move(1, to: .at(Self.drawingStart.x, Self.drawingStart.y + Self.strokeLength), over: Self.strokeDuration)
        liftAll()
    }

    mutating func landOneByOne(_ order: [(id: Int, position: TouchPoint)], gap: TimeInterval = sequentialLandingGap) {
        for (index, finger) in order.enumerated() {
            if index > 0 {
                hold(for: gap - frameInterval)
            }
            touchDown(finger.id, at: finger.position)
        }
        hold(for: Self.tapHoldDuration)
    }
}
