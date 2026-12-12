import Foundation
import GestureCore

extension CharacterClassifier {
    static func strokeTemplate(for character: CharacterGesture) -> [TouchPoint] {
        switch character {
        case .a:
            points((0, 0), (0.5, 1), (1, 0))
        case .b:
            points(
                (0, 0), (0, 1), (0.35, 0.97), (0.5, 0.87), (0.5, 0.63), (0.35, 0.53), (0, 0.5),
                (0.4, 0.47), (0.58, 0.35), (0.58, 0.15), (0.4, 0.03), (0, 0)
            )
        case .c:
            points((0.85, 1), (0.45, 0.85), (0.1, 0.55), (0.1, 0.4), (0.35, 0.1), (0.6, 0), (0.95, 0))
        case .d:
            points((0, 0), (0, 1), (0.3, 0.93), (0.6, 0.7), (0.7, 0.5), (0.6, 0.3), (0.3, 0.07), (0, 0))
        case .e:
            points(
                (0.75, 1), (0.35, 0.93), (0.05, 0.78), (0.12, 0.65), (0.4, 0.52), (0.1, 0.4), (0.02, 0.22),
                (0.3, 0.03), (0.8, 0)
            )
        case .f:
            points((0.8, 1), (0, 1), (0, 0))
        case .g:
            points((0.85, 0.9), (0.5, 1), (0.2, 0.8), (0, 0.5), (0.2, 0.2), (0.5, 0), (0.8, 0.2), (0.95, 0.45), (0.55, 0.45))
        case .h:
            points((0, 1), (0, 0), (0, 0.5), (0.6, 0.5), (0.6, 0))
        case .j:
            points((0.6, 1), (0.6, 0.2), (0.5, 0.03), (0.3, 0), (0.1, 0.05), (0, 0.2))
        case .k:
            points((0.7, 1), (0, 0.5), (0, 0.8), (0.7, 0))
        case .l:
            points((0, 1), (0, 0), (0.65, 0))
        case .m:
            points((0, 0), (0.25, 1), (0.5, 0.3), (0.75, 1), (1, 0))
        case .n:
            points((0, 0), (0, 1), (0.7, 0), (0.7, 1))
        case .o:
            points((0.5, 1), (0.2, 0.8), (0, 0.5), (0.2, 0.2), (0.5, 0), (0.8, 0.2), (1, 0.5), (0.8, 0.8), (0.5, 1))
        case .p:
            points((0, 0), (0, 1), (0.35, 0.98), (0.58, 0.87), (0.62, 0.75), (0.58, 0.63), (0.35, 0.52), (0, 0.5))
        case .q:
            strokeTemplate(for: .o) + points((1.05, 0.25))
        case .r:
            strokeTemplate(for: .p) + points((0.65, 0))
        case .s:
            points(
                (0.85, 0.88), (0.55, 1), (0.2, 0.93), (0.05, 0.75), (0.2, 0.57), (0.5, 0.5), (0.8, 0.4),
                (0.95, 0.22), (0.8, 0.05), (0.5, 0), (0.1, 0.05)
            )
        case .t:
            points((0, 1), (0.8, 1), (0.8, 0))
        case .u:
            points((0, 1), (0, 0.3), (0.1, 0.08), (0.32, 0), (0.55, 0.08), (0.65, 0.3), (0.65, 1))
        case .v:
            points((0, 1), (0.4, 0), (0.8, 1))
        case .w:
            points((0, 1), (0.25, 0), (0.5, 0.8), (0.75, 0), (1, 1))
        case .x:
            points((0, 0), (0.8, 1), (0, 1), (0.8, 0))
        case .y:
            points((0, 1), (0.35, 0.55), (0.7, 1), (0.2, 0))
        case .z:
            points((0, 1), (0.75, 1), (0, 0), (0.75, 0))
        case .up:
            points((0, 0), (0, 1))
        case .down:
            points((0, 1), (0, 0))
        case .left:
            points((1, 0), (0, 0))
        case .right:
            points((0, 0), (1, 0))
        case .leftRight:
            points((1, 0), (0, 0), (1, 0))
        case .rightLeft:
            points((0, 0), (1, 0), (0, 0))
        case .upLeft:
            points((1, 0), (1, 1), (0, 1))
        case .upRight:
            points((0, 0), (0, 1), (1, 1))
        case .leftUp:
            points((1, 0), (0, 0), (0, 1))
        case .rightUp:
            points((0, 0), (1, 0), (1, 1))
        case .slashUp:
            points((0, 0), (1, 1))
        case .slashDown:
            points((1, 1), (0, 0))
        case .backslashUp:
            points((1, 0), (0, 1))
        case .backslashDown:
            points((0, 1), (1, 0))
        }
    }

    private static func points(_ coordinates: (x: Double, y: Double)...) -> [TouchPoint] {
        coordinates.map { TouchPoint(x: $0.x, y: $0.y) }
    }
}
