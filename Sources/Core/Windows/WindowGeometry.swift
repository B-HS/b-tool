import AppKit
import CoreGraphics

enum ScreenCoordinates {
    @MainActor
    static var cursorLocation: CGPoint {
        CGEvent(source: nil)?.location ?? .zero
    }

    @MainActor
    static var primaryScreenHeight: CGFloat {
        NSScreen.screens.first?.frame.height ?? 0
    }

    @MainActor
    static func visibleFrameOfCursorScreen() -> CGRect? {
        let mouseLocation = NSEvent.mouseLocation
        let cursorScreen = NSScreen.screens.first { NSMouseInRect(mouseLocation, $0.frame, false) } ?? NSScreen.main
        return cursorScreen.map {
            displayRect(fromAppKitRect: $0.visibleFrame, primaryScreenHeight: primaryScreenHeight)
        }
    }

    static func appKitPoint(fromDisplayPoint point: CGPoint, primaryScreenHeight: CGFloat) -> CGPoint {
        CGPoint(x: point.x, y: primaryScreenHeight - point.y)
    }

    static func displayRect(fromAppKitRect rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryScreenHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}

enum WindowPlacementGeometry {
    static func frame(for placement: WindowPlacement, in visibleFrame: CGRect) -> CGRect {
        let leftWidth = (visibleFrame.width / 2).rounded(.down)
        switch placement {
        case .maximized:
            return visibleFrame
        case .leftHalf:
            return CGRect(x: visibleFrame.minX, y: visibleFrame.minY, width: leftWidth, height: visibleFrame.height)
        case .rightHalf:
            return CGRect(
                x: visibleFrame.minX + leftWidth,
                y: visibleFrame.minY,
                width: visibleFrame.width - leftWidth,
                height: visibleFrame.height
            )
        }
    }
}

struct WindowPlacementMemory<Window: Hashable> {
    private struct Record {
        let originalFrame: CGRect
        let placedFrame: CGRect
    }

    private static var frameTolerance: CGFloat {
        1
    }

    private var records: [Window: Record] = [:]

    mutating func recordPlacement(of window: Window, from currentFrame: CGRect, to placedFrame: CGRect) {
        let originalFrame = records[window].flatMap { record in
            Self.isSameFrame(record.placedFrame, currentFrame) ? record.originalFrame : nil
        } ?? currentFrame
        records[window] = Record(originalFrame: originalFrame, placedFrame: placedFrame)
    }

    mutating func restorationFrame(for window: Window, currentFrame: CGRect) -> CGRect? {
        guard let record = records.removeValue(forKey: window), Self.isSameFrame(record.placedFrame, currentFrame) else {
            return nil
        }
        return record.originalFrame
    }

    private static func isSameFrame(_ first: CGRect, _ second: CGRect) -> Bool {
        abs(first.minX - second.minX) <= frameTolerance
            && abs(first.minY - second.minY) <= frameTolerance
            && abs(first.width - second.width) <= frameTolerance
            && abs(first.height - second.height) <= frameTolerance
    }
}

struct WindowResizeStep: Equatable {
    var size: CGSize
    var reference: CGPoint
    var cursorCorrection: CGPoint?
}

enum WindowManipulationGeometry {
    private static let resizeEdgeInset: CGFloat = 3
    private static let minimumLength: CGFloat = 1

    static func movedOrigin(startFrame: CGRect, startCursor: CGPoint, cursor: CGPoint) -> CGPoint {
        CGPoint(x: startFrame.minX + cursor.x - startCursor.x, y: startFrame.minY + cursor.y - startCursor.y)
    }

    static func resizeStep(frame: CGRect, reference: CGPoint, cursor: CGPoint) -> WindowResizeStep {
        let boundedCursor = CGPoint(
            x: max(cursor.x, frame.minX + resizeEdgeInset),
            y: max(cursor.y, frame.minY + resizeEdgeInset)
        )
        let size = CGSize(
            width: max(frame.width + boundedCursor.x - reference.x, minimumLength),
            height: max(frame.height + boundedCursor.y - reference.y, minimumLength)
        )
        return WindowResizeStep(
            size: size,
            reference: boundedCursor,
            cursorCorrection: boundedCursor == cursor ? nil : boundedCursor
        )
    }
}
