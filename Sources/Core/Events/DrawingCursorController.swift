import CoreGraphics
import Foundation

@MainActor
final class DrawingCursorController: DrawingCursorControlling {
    private let input: any SyntheticInputPosting
    private var savedLocation: CGPoint?
    private var isCursorHidden = false

    init(input: any SyntheticInputPosting) {
        self.input = input
    }

    func saveCursorForDrawing() {
        savedLocation = ScreenCoordinates.cursorLocation
    }

    func hideCursorForDrawing() {
        guard !isCursorHidden else {
            return
        }
        isCursorHidden = CGDisplayHideCursor(CGMainDisplayID()) == .success
    }

    func restoreCursorAfterDrawing() {
        if isCursorHidden {
            CGDisplayShowCursor(CGMainDisplayID())
            isCursorHidden = false
        }
        if let savedLocation {
            input.moveCursor(to: savedLocation)
        }
        savedLocation = nil
    }
}
