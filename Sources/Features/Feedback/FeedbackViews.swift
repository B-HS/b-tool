import GestureCore
import SwiftUI

struct CharacterDrawingOverlayView: View {
    static let size = CGSize(width: 550, height: 400)
    private static let cornerRadius: CGFloat = 28
    private static let inset: CGFloat = 28
    private static let outlineWidth: CGFloat = 14
    private static let strokeWidth: CGFloat = 8
    private static let hintFontSize: CGFloat = 72

    var path: [TouchPoint]
    var showsStrokes: Bool
    var hint: String?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Self.cornerRadius)
                .fill(.black.opacity(0.18))
            if showsStrokes {
                Canvas { context, size in
                    let stroke = strokePath(in: size)
                    let style = { (width: CGFloat) in StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round) }
                    context.stroke(stroke, with: .color(.white.opacity(0.7)), style: style(Self.outlineWidth))
                    context.stroke(stroke, with: .color(.red.opacity(0.85)), style: style(Self.strokeWidth))
                }
            }
            if let hint {
                Text(verbatim: hint)
                    .font(.system(size: Self.hintFontSize, weight: .bold, design: .rounded))
                    .foregroundStyle(.red.opacity(0.75))
            }
        }
        .frame(width: Self.size.width, height: Self.size.height)
    }

    private func strokePath(in size: CGSize) -> Path {
        let width = size.width - Self.inset * 2
        let height = size.height - Self.inset * 2
        let points = path.map { point in
            CGPoint(x: Self.inset + point.x * width, y: Self.inset + (1 - point.y) * height)
        }
        return Path { stroke in
            stroke.addLines(points)
        }
    }
}

struct WindowManipulationIndicatorView: View {
    static let size = CGSize(width: 44, height: 44)
    private static let cornerRadius: CGFloat = 10
    private static let symbolSize: CGFloat = 20

    var mode: WindowManipulationMode

    var body: some View {
        Image(systemName: mode == .move ? "arrow.up.and.down.and.arrow.left.and.right" : "arrow.up.left.and.arrow.down.right")
            .font(.system(size: Self.symbolSize, weight: .semibold))
            .frame(width: Self.size.width, height: Self.size.height)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.cornerRadius))
    }
}

struct ActionFailureNoticeView: View {
    static let maximumWidth: CGFloat = 440
    private static let cornerRadius: CGFloat = 12

    var message: String

    var body: some View {
        Label {
            Text(verbatim: message)
                .fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Self.cornerRadius))
    }
}
