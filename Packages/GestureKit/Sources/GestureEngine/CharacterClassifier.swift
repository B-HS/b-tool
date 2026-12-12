import Foundation
import GestureCore

enum CharacterClassifier {
    private struct Feature: Sendable {
        let position: TouchPoint
        let direction: SurfaceVector
    }

    private static let sampleCount = 32
    private static let warpingWindow = 8
    private static let directionWeight = 0.35
    private static let maximumMatchDistance = 0.32
    private static let templates: [(character: CharacterGesture, features: [Feature])] = CharacterGesture.allCases
        .compactMap { character in
            features(of: strokeTemplate(for: character)).map { (character, $0) }
        }

    static func classify(_ path: [TouchPoint], aspectRatio: Double) -> CharacterGesture? {
        guard let input = features(of: path.map { TouchPoint(x: $0.x * aspectRatio, y: $0.y) }) else {
            return nil
        }
        let distances = templates.map { (character: $0.character, distance: warpedDistance(input, $0.features)) }
        guard let best = distances.min(by: { $0.distance < $1.distance }), best.distance <= maximumMatchDistance else {
            return nil
        }
        return best.character
    }

    private static func features(of points: [TouchPoint]) -> [Feature]? {
        let length = zip(points, points.dropFirst()).map { $0.distance(to: $1) }.reduce(0, +)
        guard length > 0 else {
            return nil
        }
        let xs = points.map(\.x)
        let ys = points.map(\.y)
        let minimum = TouchPoint(x: xs.min() ?? 0, y: ys.min() ?? 0)
        let maximum = TouchPoint(x: xs.max() ?? 0, y: ys.max() ?? 0)
        let center = TouchPoint.mean(of: [minimum, maximum])
        let size = max(maximum.x - minimum.x, maximum.y - minimum.y)
        let samples = resample(points, totalLength: length)
        return zip(samples, samples.dropFirst()).map { start, end in
            let step = end - start
            let stepLength = step.length
            let midpoint = TouchPoint.mean(of: [start, end])
            return Feature(
                position: TouchPoint(x: (midpoint.x - center.x) / size, y: (midpoint.y - center.y) / size),
                direction: stepLength > 0 ? SurfaceVector(dx: step.dx / stepLength, dy: step.dy / stepLength) : step
            )
        }
    }

    private static func resample(_ points: [TouchPoint], totalLength: Double) -> [TouchPoint] {
        let interval = totalLength / Double(sampleCount)
        var samples: [TouchPoint] = []
        var segmentIndex = 0
        var segmentStartDistance = 0.0
        for sampleIndex in 0..<sampleCount {
            let target = Double(sampleIndex) * interval
            while segmentIndex < points.count - 2,
                  segmentStartDistance + points[segmentIndex].distance(to: points[segmentIndex + 1]) < target {
                segmentStartDistance += points[segmentIndex].distance(to: points[segmentIndex + 1])
                segmentIndex += 1
            }
            let start = points[segmentIndex]
            let end = points[segmentIndex + 1]
            let segmentLength = start.distance(to: end)
            let progress = segmentLength > 0 ? (target - segmentStartDistance) / segmentLength : 0
            samples.append(TouchPoint(x: start.x + (end.x - start.x) * progress, y: start.y + (end.y - start.y) * progress))
        }
        return samples + [points[points.count - 1]]
    }

    private static func warpedDistance(_ input: [Feature], _ template: [Feature]) -> Double {
        let count = input.count
        var previousRow = [Double](repeating: .infinity, count: count)
        for inputIndex in 0..<count {
            var row = [Double](repeating: .infinity, count: count)
            let window = max(0, inputIndex - warpingWindow)...min(count - 1, inputIndex + warpingWindow)
            for templateIndex in window {
                let cost = distance(input[inputIndex], template[templateIndex])
                guard inputIndex > 0 || templateIndex > 0 else {
                    row[templateIndex] = cost
                    continue
                }
                let diagonal = templateIndex > 0 ? previousRow[templateIndex - 1] : .infinity
                let horizontal = templateIndex > 0 ? row[templateIndex - 1] : .infinity
                row[templateIndex] = cost + min(previousRow[templateIndex], diagonal, horizontal)
            }
            previousRow = row
        }
        return previousRow[count - 1] / Double(count)
    }

    private static func distance(_ first: Feature, _ second: Feature) -> Double {
        let turn = SurfaceVector(dx: first.direction.dx - second.direction.dx, dy: first.direction.dy - second.direction.dy)
        return first.position.distance(to: second.position) + directionWeight * turn.length
    }
}
