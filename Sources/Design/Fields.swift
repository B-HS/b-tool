import SwiftUI

struct TextBox: View {
    let label: LocalizedStringResource
    @Binding var text: String
    var placeholder: LocalizedStringResource?
    var isSecret = false
    var hasError = false
    var size = ButtonSize.sm
    var onSubmit: () -> Void = {}
    @FocusState private var isFocused: Bool

    init(
        _ label: LocalizedStringResource,
        text: Binding<String>,
        placeholder: LocalizedStringResource? = nil,
        isSecret: Bool = false,
        hasError: Bool = false,
        size: ButtonSize = .sm,
        onSubmit: @escaping () -> Void = {}
    ) {
        self.label = label
        self.placeholder = placeholder
        self.isSecret = isSecret
        self.hasError = hasError
        self.size = size
        self.onSubmit = onSubmit
        _text = text
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Metric.radius)
        field
            .textFieldStyle(.plain)
            .text(.label)
            .foregroundStyle(.ink)
            .focused($isFocused)
            .onSubmit(onSubmit)
            .padding(.horizontal, 10)
            .frame(height: size.height)
            .background(.card, in: shape)
            .overlay { shape.strokeBorder(hasError ? Tone.destructive : isFocused ? .ring : .field) }
            .contentShape(.rect)
            .onTapGesture { isFocused = true }
            .accessibilityLabel(Text(label))
    }

    @ViewBuilder
    private var field: some View {
        let prompt = placeholder.map { Text($0).foregroundStyle(.mutedInk) } ?? Text(verbatim: "")
        if isSecret {
            SecureField(text: $text, prompt: prompt) { Text(label) }
        } else {
            TextField(text: $text, prompt: prompt) { Text(label) }
        }
    }
}

struct BoxSlider: View {
    private static let thumbSize = CGSize(width: 8, height: 16)

    let label: LocalizedStringResource
    @Binding var value: Double
    var range: ClosedRange<Double> = 0...1
    var step: Double?
    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled

    init(_ label: LocalizedStringResource, value: Binding<Double>, in range: ClosedRange<Double> = 0...1, step: Double? = nil) {
        self.label = label
        self.range = range
        self.step = step
        _value = value
    }

    var body: some View {
        GeometryReader { proxy in
            let travel = max(proxy.size.width - Self.thumbSize.width, 1)
            let offset = travel * fraction
            ZStack(alignment: .leading) {
                Rectangle().fill(.border).frame(height: Metric.line)
                Rectangle().fill(.ink).frame(width: offset, height: Metric.line)
                RoundedRectangle(cornerRadius: Metric.thumbRadius)
                    .fill(Tone.strong.faded(isHovered ? 0.85 : 1))
                    .frame(width: Self.thumbSize.width, height: Self.thumbSize.height)
                    .offset(x: offset)
            }
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0).onChanged { drag in
                    setFraction((drag.location.x - Self.thumbSize.width / 2) / travel)
                }
            )
        }
        .frame(height: ButtonSize.xs.height)
        .onHover { isHovered = $0 }
        .opacity(isEnabled ? 1 : Metric.disabledOpacity)
        .accessibilityRepresentation {
            Slider(value: $value, in: range) { Text(label) }
        }
    }

    private var fraction: Double {
        let span = range.upperBound - range.lowerBound
        return span > 0 ? min(max((value - range.lowerBound) / span, 0), 1) : 0
    }

    private func setFraction(_ newFraction: Double) {
        let raw = range.lowerBound + min(max(newFraction, 0), 1) * (range.upperBound - range.lowerBound)
        let stepped = step.map { range.lowerBound + ((raw - range.lowerBound) / $0).rounded() * $0 } ?? raw
        let bounded = min(max(stepped, range.lowerBound), range.upperBound)
        if bounded != value {
            value = bounded
        }
    }
}
