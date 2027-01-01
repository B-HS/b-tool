import SwiftUI

struct Choice<Value: Hashable> {
    let value: Value
    let label: LocalizedStringResource

    init(_ value: Value, _ label: LocalizedStringResource) {
        self.value = value
        self.label = label
    }
}

struct Segments<Value: Hashable>: View {
    let label: LocalizedStringResource
    let choices: [Choice<Value>]
    @Binding var selection: Value
    @Environment(\.isEnabled) private var isEnabled

    init(_ label: LocalizedStringResource, selection: Binding<Value>, choices: [Choice<Value>]) {
        self.label = label
        self.choices = choices
        _selection = selection
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Metric.radius)
        HStack(spacing: 0) {
            ForEach(choices.indices, id: \.self) { index in
                if index > 0 {
                    Hairline(isVertical: true)
                }
                cell(choices[index])
            }
        }
        .frame(height: ButtonSize.sm.height)
        .background(.card)
        .clipShape(shape)
        .overlay { shape.strokeBorder(.border) }
        .opacity(isEnabled ? 1 : Metric.disabledOpacity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(label))
    }

    private func cell(_ choice: Choice<Value>) -> some View {
        let isOn = choice.value == selection
        return Button {
            selection = choice.value
        } label: {
            Hovering { isHovered in
                Text(choice.label)
                    .text(.note, .medium)
                    .lineLimit(1)
                    .foregroundStyle(isOn ? Tone.background : isHovered ? .ink : .mutedInk)
                    .padding(.horizontal, 10)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(isOn ? Tone.ink : isHovered ? .muted.faded(0.6) : .clear)
                    .contentShape(.rect)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}

struct TabStrip<Value: Hashable>: View {
    let choices: [Choice<Value>]
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 0) {
            ForEach(choices, id: \.value) { choice in
                let isOn = choice.value == selection
                Button {
                    selection = choice.value
                } label: {
                    Hovering { isHovered in
                        Text(choice.label)
                            .text(.label, .medium)
                            .foregroundStyle(isOn || isHovered ? Tone.ink : .mutedInk)
                            .padding(.horizontal, Metric.side)
                            .frame(maxHeight: .infinity)
                            .background(isOn ? Tone.card : isHovered ? .muted.faded(0.6) : .clear)
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(isOn ? Tone.ink : .clear).frame(height: Metric.line)
                            }
                            .contentShape(.rect)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isOn ? .isSelected : [])
                Hairline(isVertical: true)
            }
        }
        .accessibilityElement(children: .contain)
    }
}

struct SelectBox<Value: Hashable>: View {
    let label: LocalizedStringResource
    let choices: [Choice<Value>]
    @Binding var selection: Value
    var width: CGFloat?

    init(_ label: LocalizedStringResource, selection: Binding<Value>, choices: [Choice<Value>], width: CGFloat? = nil) {
        self.label = label
        self.choices = choices
        self.width = width
        _selection = selection
    }

    var body: some View {
        Menu {
            Picker(selection: $selection) {
                ForEach(choices, id: \.value) { choice in
                    Text(choice.label).tag(choice.value)
                }
            } label: {
                Text(label)
            }
            .pickerStyle(.inline)
            .labelsHidden()
        } label: {
            SelectFace(name: label, text: choices.first { $0.value == selection }?.label ?? "선택 안 함", width: width)
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.box())
        .fixedSize(horizontal: width == nil, vertical: true)
    }
}

struct SelectFace: View {
    let name: LocalizedStringResource
    let text: LocalizedStringResource
    var width: CGFloat?

    var body: some View {
        HStack(spacing: Metric.gap) {
            Text(text).lineLimit(1).truncationMode(.middle)
            if width != nil {
                Spacer(minLength: 0)
            }
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 8, weight: .semibold))
                .foregroundStyle(.mutedInk)
        }
        .frame(width: width)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(name))
        .accessibilityValue(Text(text))
    }
}
