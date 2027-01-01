import SwiftUI

struct Hairline: View {
    var isVertical = false

    var body: some View {
        Rectangle()
            .fill(.border)
            .frame(width: isVertical ? Metric.line : nil, height: isVertical ? nil : Metric.line)
            .accessibilityHidden(true)
    }
}

struct Hovering<Content: View>: View {
    @State private var isHovered = false
    @ViewBuilder let content: (Bool) -> Content

    var body: some View {
        content(isHovered).onHover { isHovered = $0 }
    }
}

extension LocalizedStringResource {
    static func verbatim(_ text: String) -> LocalizedStringResource {
        "\(text)"
    }
}
