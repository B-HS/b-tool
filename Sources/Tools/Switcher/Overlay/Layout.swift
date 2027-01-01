import CoreGraphics
import SwitcherKit

enum Layout {
    static let titleHeight: CGFloat = 28
    private static let border: CGFloat = 2
    private static let widthShare = 0.86
    private static let heightShare = 0.85
    private static let columnFactor = 1.7
    private static let manualRange = 80...600
    private static let aspectRatio = 1.45
    private static let iconScale = 0.72
    private static let titleRowHeight: CGFloat = 36

    static func cellSize(for style: AppearanceStyle, size: AppearanceSize, manualHeight: Int) -> CGSize {
        let thumbnail = thumbnailSize(for: size, manualHeight: manualHeight)
        switch style {
        case .thumbnails:
            return thumbnail
        case .appIcons:
            let side = (thumbnail.height * iconScale).rounded()
            return CGSize(width: side * 1.2, height: side + titleHeight)
        case .titles:
            return CGSize(width: (thumbnail.width * 2).rounded(), height: titleRowHeight)
        }
    }

    static func compute(
        count: Int,
        style: AppearanceStyle,
        size: AppearanceSize,
        preferredColumns: Int,
        manualHeight: Int,
        visible: CGRect
    ) -> (cell: CGSize, columns: Int, panel: CGSize) {
        let cell = cellSize(for: style, size: size, manualHeight: manualHeight)
        let count = max(1, count)
        let columns = columns(count: count, style: style, preferred: preferredColumns, cellWidth: cell.width, visible: visible)
        let rows = (count + columns - 1) / columns
        let width = CGFloat(columns) * cell.width + border
        let height = CGFloat(rows) * cell.height + border
        return (cell, columns, CGSize(width: width, height: min(height, visible.height * heightShare)))
    }

    private static func columns(
        count: Int,
        style: AppearanceStyle,
        preferred: Int,
        cellWidth: CGFloat,
        visible: CGRect
    ) -> Int {
        guard style != .titles else {
            return 1
        }
        let fitting = max(1, Int((visible.width * widthShare) / cellWidth))
        let ideal = preferred > 0 ? preferred : Int((Double(count).squareRoot() * columnFactor).rounded(.up))
        return max(1, min(ideal, fitting, count))
    }

    private static func thumbnailSize(for size: AppearanceSize, manualHeight: Int) -> CGSize {
        switch size {
        case .small: CGSize(width: 180, height: 132)
        case .medium: CGSize(width: 232, height: 168)
        case .large: CGSize(width: 312, height: 220)
        case .auto: CGSize(width: 256, height: 184)
        case .manual:
            CGSize(
                width: (CGFloat(manualHeight.clamped(to: manualRange)) * aspectRatio).rounded(),
                height: CGFloat(manualHeight.clamped(to: manualRange))
            )
        }
    }
}
