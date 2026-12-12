import Foundation

/// Every drawn character gesture: 25 letters (no `I`) and 14 directional strokes.
/// Raw values are persisted and must not change.
public enum CharacterGesture: String, Hashable, Sendable, Codable, CodingKeyRepresentable, CaseIterable {
    case a
    case b
    case c
    case d
    case e
    case f
    case g
    case h
    case j
    case k
    case l
    case m
    case n
    case o
    case p
    case q
    case r
    case s
    case t
    case u
    case v
    case w
    case x
    case y
    case z
    case up
    case down
    case left
    case right
    case leftRight
    case rightLeft
    case upLeft
    case upRight
    case leftUp
    case rightUp
    case slashUp
    case slashDown
    case backslashUp
    case backslashDown

    /// `true` for the 25 letters, `false` for the directional strokes.
    public var isLetter: Bool {
        rawValue.count == 1
    }
}
