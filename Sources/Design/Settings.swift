import SwiftUI

struct SettingsSection<Content: View>: View {
    let title: LocalizedStringResource
    var count: Int?
    @ViewBuilder let content: () -> Content

    init(_ title: LocalizedStringResource, count: Int? = nil, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.count = count
        self.content = content
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Metric.gap) {
                Text(title).text(.label, .semibold).foregroundStyle(.ink)
                if let count {
                    Text(count, format: .number).text(.note, .regular, .mono).foregroundStyle(.mutedInk)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Metric.side)
            .frame(height: Metric.section - Metric.line)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Hairline()
            content()
        }
    }
}

struct SettingsRow<Control: View>: View {
    let title: LocalizedStringResource
    var hint: LocalizedStringResource?
    @ViewBuilder let control: () -> Control

    init(_ title: LocalizedStringResource, hint: LocalizedStringResource? = nil, @ViewBuilder control: @escaping () -> Control) {
        self.title = title
        self.hint = hint
        self.control = control
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 24) {
                SettingsWords(title: title, hint: hint)
                control()
            }
            .settingsRowFrame(hasHint: hint != nil)
            Hairline()
        }
        .background(.card)
    }
}

struct SettingsWords: View {
    let title: LocalizedStringResource
    var hint: LocalizedStringResource?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).text(.label, .medium).foregroundStyle(.ink).paragraph()
            if let hint {
                Text(hint).text(.note).foregroundStyle(.mutedInk).paragraph()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .multilineTextAlignment(.leading)
    }
}

struct SettingsToggle: View {
    let title: LocalizedStringResource
    var hint: LocalizedStringResource?
    @Binding var isOn: Bool

    init(_ title: LocalizedStringResource, hint: LocalizedStringResource? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.hint = hint
        _isOn = isOn
    }

    var body: some View {
        VStack(spacing: 0) {
            Toggle(isOn: $isOn) {
                SettingsWords(title: title, hint: hint)
            }
            .toggleStyle(.boxSwitch)
            .settingsRowFrame(hasHint: hint != nil)
            Hairline()
        }
        .background(.card)
    }
}

struct SettingsSlider: View {
    private static let controlWidth: CGFloat = 220
    private static let valueWidth: CGFloat = 52

    let title: LocalizedStringResource
    var hint: LocalizedStringResource?
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double?
    let valueText: String

    init(
        _ title: LocalizedStringResource,
        hint: LocalizedStringResource? = nil,
        value: Binding<Double>,
        in range: ClosedRange<Double>,
        step: Double? = nil,
        valueText: String
    ) {
        self.title = title
        self.hint = hint
        self.range = range
        self.step = step
        self.valueText = valueText
        _value = value
    }

    var body: some View {
        SettingsRow(title, hint: hint) {
            HStack(spacing: Metric.gap) {
                BoxSlider(title, value: $value, in: range, step: step).frame(width: Self.controlWidth)
                Text(verbatim: valueText)
                    .text(.note, .regular, .mono)
                    .foregroundStyle(.mutedInk)
                    .frame(width: Self.valueWidth, alignment: .trailing)
            }
        }
    }
}

struct SettingsFootnote: View {
    let text: LocalizedStringResource

    init(_ text: LocalizedStringResource) {
        self.text = text
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(text)
                .text(.note)
                .foregroundStyle(.mutedInk)
                .paragraph()
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Metric.side)
                .padding(.vertical, 10)
            Hairline()
        }
    }
}

struct PageScroll<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        ThinScroll {
            VStack(spacing: 0) { content() }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Tone.background)
    }
}

private extension View {
    func settingsRowFrame(hasHint: Bool) -> some View {
        padding(.horizontal, Metric.side)
            .padding(.vertical, hasHint ? Metric.gap : 4)
            .frame(minHeight: (hasHint ? Metric.settingsRowTall : Metric.subBar) - Metric.line)
    }
}
