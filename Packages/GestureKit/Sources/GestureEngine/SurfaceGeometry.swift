import Foundation
import GestureCore

struct SurfaceVector: Hashable, Sendable {
    var dx: Double
    var dy: Double

    var squaredLength: Double {
        dx * dx + dy * dy
    }

    var length: Double {
        squaredLength.squareRoot()
    }

    func cosine(with other: SurfaceVector) -> Double {
        let lengths = length * other.length
        guard lengths > 0 else {
            return 0
        }
        return (dx * other.dx + dy * other.dy) / lengths
    }
}

extension TouchPoint {
    var diagonalRank: Double {
        x + y
    }

    static func - (lhs: TouchPoint, rhs: TouchPoint) -> SurfaceVector {
        SurfaceVector(dx: lhs.x - rhs.x, dy: lhs.y - rhs.y)
    }

    static func mean(of points: [TouchPoint]) -> TouchPoint {
        let count = Double(points.count)
        return TouchPoint(
            x: points.map(\.x).reduce(0, +) / count,
            y: points.map(\.y).reduce(0, +) / count
        )
    }

    func distance(to other: TouchPoint) -> Double {
        (self - other).length
    }

    func mirrored(for handedness: Handedness) -> TouchPoint {
        switch handedness {
        case .right:
            self
        case .left:
            TouchPoint(x: 1 - x, y: y)
        }
    }
}
