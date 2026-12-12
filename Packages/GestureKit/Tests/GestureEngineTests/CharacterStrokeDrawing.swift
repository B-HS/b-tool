import XCTest
import GestureCore
import GestureEngine

struct SeededNoise {
    private static let increment: UInt64 = 0x9E37_79B9_7F4A_7C15
    private static let firstMultiplier: UInt64 = 0xBF58_476D_1CE4_E5B9
    private static let secondMultiplier: UInt64 = 0x94D0_49BB_1331_11EB
    private static let unitScale = 1.0 / Double(UInt64.max)

    private var state: UInt64

    init(seed: UInt64) {
        state = seed
    }

    mutating func next(amplitude: Double) -> Double {
        state &+= Self.increment
        var value = state
        value = (value ^ (value >> 30)) &* Self.firstMultiplier
        value = (value ^ (value >> 27)) &* Self.secondMultiplier
        value ^= value >> 31
        return (Double(value) * Self.unitScale * 2 - 1) * amplitude
    }
}

struct StrokeStyle {
    static let standard = StrokeStyle()
    static let twoFingerSpread = 0.4

    var sizeMillimeters = 30.0
    var speedMillimetersPerSecond = 150.0
    var noiseMillimeters = 0.0
    var seed: UInt64 = 1
    var center = point(0.5, 0.5)
}

enum IdealStroke {
    static func shape(for character: CharacterGesture) -> [TouchPoint] {
        switch character {
        case .a: [point(0, 0), point(0.4, 1), point(0.8, 0)]
        case .b: [point(0, 0), point(0, 1), point(0.5, 0.75), point(0, 0.5), point(0.55, 0.25), point(0, 0)]
        case .c: [point(0.8, 1), point(0, 0.5), point(0.5, 0), point(0.9, 0)]
        case .d: [point(0, 0), point(0, 1), point(0.7, 0.5), point(0, 0)]
        case .e: [point(0.7, 1), point(0, 0.75), point(0.5, 0.5), point(0, 0.25), point(0.7, 0)]
        case .f: [point(0.7, 1), point(0, 1), point(0, 0)]
        case .g: [point(0.8, 1), point(0, 0.5), point(0.45, 0), point(0.9, 0.45), point(0.45, 0.45)]
        case .h: [point(0, 1), point(0, 0), point(0, 0.5), point(0.6, 0.5), point(0.6, 0)]
        case .j: [point(0.6, 1), point(0.6, 0.1), point(0, 0.2)]
        case .k: [point(0.7, 1), point(0, 0.5), point(0, 0.8), point(0.7, 0)]
        case .l: [point(0, 1), point(0, 0), point(0.6, 0)]
        case .m: [point(0, 0), point(0.25, 1), point(0.5, 0.2), point(0.75, 1), point(1, 0)]
        case .n: [point(0, 0), point(0, 1), point(0.7, 0), point(0.7, 1)]
        case .o: [point(0.5, 1), point(0, 0.5), point(0.5, 0), point(1, 0.5), point(0.5, 1)]
        case .p: [point(0, 0), point(0, 1), point(0.6, 0.75), point(0, 0.5)]
        case .q: [point(0.5, 1), point(0, 0.5), point(0.5, 0), point(1, 0.5), point(0.5, 1), point(1.1, 0.3)]
        case .r: [point(0, 0), point(0, 1), point(0.6, 0.75), point(0, 0.5), point(0.6, 0)]
        case .s: [point(0.8, 1), point(0, 0.75), point(0.7, 0.4), point(0.4, 0), point(0, 0)]
        case .t: [point(0, 1), point(0.8, 1), point(0.8, 0)]
        case .u: [point(0, 1), point(0, 0), point(0.6, 0), point(0.6, 1)]
        case .v: [point(0, 1), point(0.4, 0), point(0.8, 1)]
        case .w: [point(0, 1), point(0.2, 0), point(0.4, 1), point(0.6, 0), point(0.8, 1)]
        case .x: [point(0, 0), point(0.8, 1), point(0, 1), point(0.8, 0)]
        case .y: [point(0, 1), point(0.35, 0.5), point(0.7, 1), point(0.1, 0)]
        case .z: [point(0, 1), point(0.8, 1), point(0, 0), point(0.8, 0)]
        case .up: [point(0, 0), point(0, 1)]
        case .down: [point(0, 1), point(0, 0)]
        case .left: [point(1, 0), point(0, 0)]
        case .right: [point(0, 0), point(1, 0)]
        case .leftRight: [point(1, 0), point(0, 0), point(1, 0)]
        case .rightLeft: [point(0, 0), point(1, 0), point(0, 0)]
        case .upLeft: [point(0.8, 0), point(0.8, 1), point(0, 1)]
        case .upRight: [point(0, 0), point(0, 1), point(0.8, 1)]
        case .leftUp: [point(0.8, 0), point(0, 0), point(0, 1)]
        case .rightUp: [point(0, 0), point(0.8, 0), point(0.8, 1)]
        case .slashUp: [point(0, 0), point(0.6, 1)]
        case .slashDown: [point(0.6, 1), point(0, 0)]
        case .backslashUp: [point(0.6, 0), point(0, 1)]
        case .backslashDown: [point(0, 1), point(0.6, 0)]
        }
    }
}

extension TouchFrameScript {
    mutating func drawWithTwoFingers(_ shape: [TouchPoint], style: StrokeStyle = .standard, liftsAtEnd: Bool = true) {
        var leftNoise = SeededNoise(seed: style.seed)
        var rightNoise = SeededNoise(seed: style.seed &+ 1)
        let offset = StrokeStyle.twoFingerSpread / 2
        let positions = surfacePath(shape, style: style).map { midpoint in
            [
                1: jittered(point(midpoint.x - offset, midpoint.y), &leftNoise, style),
                2: jittered(point(midpoint.x + offset, midpoint.y), &rightNoise, style),
            ]
        }
        touchDown(positions[0])
        for fingers in positions.dropFirst() {
            move(fingers, over: frameInterval)
        }
        if liftsAtEnd {
            liftAll()
        }
    }

    mutating func trace(_ id: Int, along shape: [TouchPoint], style: StrokeStyle = .standard) {
        var noise = SeededNoise(seed: style.seed)
        for position in surfacePath(shape, style: style).dropFirst() {
            move(id, to: jittered(position, &noise, style), over: frameInterval)
        }
    }

    func surfacePath(_ shape: [TouchPoint], style: StrokeStyle) -> [TouchPoint] {
        let surface = surface ?? TouchFrameScript.defaultSurface
        let xs = shape.map(\.x)
        let ys = shape.map(\.y)
        let minimum = point(xs.min() ?? 0, ys.min() ?? 0)
        let maximum = point(xs.max() ?? 0, ys.max() ?? 0)
        let scale = style.sizeMillimeters / max(maximum.x - minimum.x, maximum.y - minimum.y)
        let millimeters = shape.map {
            point(($0.x - (minimum.x + maximum.x) / 2) * scale, ($0.y - (minimum.y + maximum.y) / 2) * scale)
        }
        let stepLength = style.speedMillimetersPerSecond * frameInterval
        var path = [millimeters[0]]
        var carried = 0.0
        for (start, end) in zip(millimeters, millimeters.dropFirst()) {
            let length = ((end.x - start.x) * (end.x - start.x) + (end.y - start.y) * (end.y - start.y)).squareRoot()
            var offset = stepLength - carried
            while offset <= length {
                let progress = offset / length
                path.append(point(start.x + (end.x - start.x) * progress, start.y + (end.y - start.y) * progress))
                offset += stepLength
            }
            carried = length - (offset - stepLength)
        }
        path.append(millimeters[millimeters.count - 1])
        return path.map {
            point(style.center.x + $0.x / surface.widthMillimeters, style.center.y + $0.y / surface.heightMillimeters)
        }
    }

    private func jittered(_ position: TouchPoint, _ noise: inout SeededNoise, _ style: StrokeStyle) -> TouchPoint {
        let surface = surface ?? TouchFrameScript.defaultSurface
        return point(
            position.x + noise.next(amplitude: style.noiseMillimeters) / surface.widthMillimeters,
            position.y + noise.next(amplitude: style.noiseMillimeters) / surface.heightMillimeters
        )
    }
}

func drawingConfiguration(
    oneFinger: Bool = false,
    twoFinger: Bool = true,
    excluding excludedGestures: Set<TrackpadGesture> = []
) -> GestureRecognizerConfiguration {
    makeConfiguration(
        excluding: excludedGestures,
        characterRecognition: CharacterRecognitionSettings(
            isEnabled: true,
            isOneFingerDrawingEnabled: oneFinger,
            isTwoFingerDrawingEnabled: twoFinger
        )
    )
}

func recognizedCharacter(drawing shape: [TouchPoint], style: StrokeStyle = .standard) -> CharacterGesture? {
    var harness = GestureHarness(configuration: drawingConfiguration())
    harness.script.drawWithTwoFingers(shape, style: style)
    return harness.play().endedCharacter
}

extension Array where Element == GestureEvent {
    var characterDrawingEvents: [CharacterDrawingEvent] {
        compactMap { event in
            guard case .characterDrawing(let drawingEvent) = event else {
                return nil
            }
            return drawingEvent
        }
    }

    var endedCharacter: CharacterGesture? {
        for event in characterDrawingEvents {
            if case .ended(let character) = event {
                return character
            }
        }
        return nil
    }

    var autoScrollEvents: [AutoScrollEvent] {
        compactMap { event in
            guard case .autoScroll(let scrollEvent) = event else {
                return nil
            }
            return scrollEvent
        }
    }
}
