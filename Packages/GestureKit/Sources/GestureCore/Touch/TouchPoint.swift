import Foundation

/// A position on the touch surface in normalized surface coordinates.
///
/// `(0, 0)` is the bottom-left corner and `(1, 1)` the top-right corner of the sensing area as the user
/// sees the trackpad. `x` grows to the right and `y` grows away from the user. The axes are not
/// aspect-corrected: one unit of `x` is the full physical width and one unit of `y` the full physical
/// height (see ``TouchSurface``). Values slightly outside `0...1` can occur at the edges.
public struct TouchPoint: Hashable, Sendable, Codable {
    public var x: Double
    public var y: Double

    public init(x: Double, y: Double) {
        self.x = x
        self.y = y
    }
}

/// A velocity on the touch surface in normalized surface units per second, using the axes of ``TouchPoint``.
public struct TouchVelocity: Hashable, Sendable, Codable {
    public static let zero = TouchVelocity(dx: 0, dy: 0)

    public var dx: Double
    public var dy: Double

    public init(dx: Double, dy: Double) {
        self.dx = dx
        self.dy = dy
    }
}
