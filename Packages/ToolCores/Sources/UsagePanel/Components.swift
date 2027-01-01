import SwiftUI
import UsageCore

struct ProviderBadge: View {
  let icon: IconSource
  let tint: RGBAColor
  let size: CGFloat
  let registry: IconRendererRegistry
  var dimmed: Bool = false

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
        .fill(
          LinearGradient(
            colors: [Color(rgba: tint), Color(rgba: tint).opacity(0.78)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
          )
        )
      IconView(source: icon, size: size * 0.54, tint: .white, registry: registry)
    }
    .frame(width: size, height: size)
    .opacity(dimmed ? 0.5 : 1)
  }
}

struct MetricBar: View {
  let fraction: Double?
  let color: Color
  let track: Color
  let height: CGFloat

  var body: some View {
    GeometryReader { proxy in
      ZStack(alignment: .leading) {
        Capsule(style: .continuous)
          .fill(track)
        if let fraction {
          let clamped = min(max(fraction, 0), 1)
          Capsule(style: .continuous)
            .fill(color)
            .frame(width: clamped > 0 ? max(2, proxy.size.width * clamped) : 0)
        }
      }
    }
    .frame(height: height)
  }
}

struct StatusPill: View {
  let text: String
  let color: Color

  var body: some View {
    Text(text)
      .font(.system(size: 10, weight: .semibold))
      .foregroundStyle(color)
      .padding(.horizontal, 6)
      .padding(.vertical, 2)
      .background(Capsule().fill(color.opacity(0.14)))
  }
}
