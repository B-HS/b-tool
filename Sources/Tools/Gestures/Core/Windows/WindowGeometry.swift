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

    @MainActor
    static var visibleFrames: [CGRect] {
        NSScreen.screens.map { displayRect(fromAppKitRect: $0.visibleFrame, primaryScreenHeight: primaryScreenHeight) }
    }

    static func appKitPoint(fromDisplayPoint point: CGPoint, primaryScreenHeight: CGFloat) -> CGPoint {
        CGPoint(x: point.x, y: primaryScreenHeight - point.y)
    }

    static func displayRect(fromAppKitRect rect: CGRect, primaryScreenHeight: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: primaryScreenHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}

enum WindowPlacementGeometry {
    private static let almostMaximizedShare: CGFloat = 0.9
    private static let sizeStep: CGFloat = 30
    private static let minimumShare: CGFloat = 0.25
    private static let edgeTolerance: CGFloat = 1

    static func frame(for placement: WindowPlacement, in visible: CGRect, current: CGRect = .zero) -> CGRect {
        let leftWidth = (visible.width / 2).rounded(.down)
        let topHeight = (visible.height / 2).rounded(.down)
        let rightX = visible.minX + leftWidth
        let bottomY = visible.minY + topHeight
        let rightWidth = visible.width - leftWidth
        let bottomHeight = visible.height - topHeight
        switch placement {
        case .maximized:
            return visible
        case .leftHalf:
            return CGRect(x: visible.minX, y: visible.minY, width: leftWidth, height: visible.height)
        case .rightHalf:
            return CGRect(x: rightX, y: visible.minY, width: rightWidth, height: visible.height)
        case .topHalf:
            return CGRect(x: visible.minX, y: visible.minY, width: visible.width, height: topHeight)
        case .bottomHalf:
            return CGRect(x: visible.minX, y: bottomY, width: visible.width, height: bottomHeight)
        case .topLeft:
            return CGRect(x: visible.minX, y: visible.minY, width: leftWidth, height: topHeight)
        case .topRight:
            return CGRect(x: rightX, y: visible.minY, width: rightWidth, height: topHeight)
        case .bottomLeft:
            return CGRect(x: visible.minX, y: bottomY, width: leftWidth, height: bottomHeight)
        case .bottomRight:
            return CGRect(x: rightX, y: bottomY, width: rightWidth, height: bottomHeight)
        case .centerHalf:
            return centered(CGSize(width: leftWidth, height: visible.height), in: visible)
        case .almostMaximized:
            let size = CGSize(width: visible.width * almostMaximizedShare, height: visible.height * almostMaximizedShare)
            return centered(size, in: visible)
        case .fullHeight:
            return CGRect(x: current.minX, y: visible.minY, width: current.width, height: visible.height)
        case .centered:
            let size = CGSize(width: min(current.width, visible.width), height: min(current.height, visible.height))
            return centered(size, in: visible)
        case .larger:
            return resized(current, by: sizeStep, in: visible)
        case .smaller:
            return resized(current, by: -sizeStep, in: visible)
        case .nextDisplay, .previousDisplay:
            return current
        }
    }

    static func moved(_ frame: CGRect, from source: CGRect, to destination: CGRect) -> CGRect {
        guard source.width > 0, source.height > 0 else {
            return frame
        }
        let horizontal = destination.width / source.width
        let vertical = destination.height / source.height
        return keptInside(
            CGRect(
                x: (destination.minX + (frame.minX - source.minX) * horizontal).rounded(),
                y: (destination.minY + (frame.minY - source.minY) * vertical).rounded(),
                width: min((frame.width * horizontal).rounded(), destination.width),
                height: min((frame.height * vertical).rounded(), destination.height)
            ),
            in: destination
        )
    }

    static func keptInside(_ frame: CGRect, in visible: CGRect) -> CGRect {
        CGRect(
            x: max(min(frame.minX, visible.maxX - frame.width), visible.minX),
            y: max(min(frame.minY, visible.maxY - frame.height), visible.minY),
            width: frame.width,
            height: frame.height
        )
    }

    static func indexOfScreen(holding frame: CGRect, among screens: [CGRect]) -> Int? {
        let areas = screens.map { screen in
            let overlap = screen.intersection(frame)
            return overlap.isNull ? 0 : overlap.width * overlap.height
        }
        return areas.indices.max { areas[$0] < areas[$1] }
    }

    private static func centered(_ size: CGSize, in visible: CGRect) -> CGRect {
        let size = CGSize(width: size.width.rounded(), height: size.height.rounded())
        return CGRect(
            x: (visible.midX - size.width / 2).rounded(),
            y: (visible.midY - size.height / 2).rounded(),
            width: size.width,
            height: size.height
        )
    }

    private static func resized(_ current: CGRect, by step: CGFloat, in visible: CGRect) -> CGRect {
        let fillsWidth = touches(current.minX, visible.minX) && touches(current.maxX, visible.maxX)
        let fillsHeight = touches(current.minY, visible.minY) && touches(current.maxY, visible.maxY)
        let horizontal = length(
            origin: current.minX, length: current.width, bounds: visible.minX...visible.maxX,
            step: fillsWidth && !fillsHeight ? 0 : step
        )
        let vertical = length(
            origin: current.minY, length: current.height, bounds: visible.minY...visible.maxY,
            step: fillsHeight && !fillsWidth ? 0 : step
        )
        return CGRect(x: horizontal.origin, y: vertical.origin, width: horizontal.length, height: vertical.length)
    }

    private static func length(
        origin: CGFloat,
        length: CGFloat,
        bounds: ClosedRange<CGFloat>,
        step: CGFloat
    ) -> (origin: CGFloat, length: CGFloat) {
        let available = bounds.upperBound - bounds.lowerBound
        let smallest = min(length, available * minimumShare)
        let newLength = min(max(length + step, smallest), available)
        let isAtStart = touches(origin, bounds.lowerBound)
        let isAtEnd = touches(origin + length, bounds.upperBound)
        var newOrigin = origin - (newLength - length) / 2
        if isAtStart != isAtEnd {
            newOrigin = isAtStart ? bounds.lowerBound : bounds.upperBound - newLength
        }
        return (max(min(newOrigin, bounds.upperBound - newLength), bounds.lowerBound), newLength)
    }

    private static func touches(_ first: CGFloat, _ second: CGFloat) -> Bool {
        abs(first - second) <= edgeTolerance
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
