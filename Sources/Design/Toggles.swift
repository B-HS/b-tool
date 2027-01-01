import SwiftUI

struct BoxSwitchStyle: ToggleStyle {
    var showsLabel = true
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let isOn = configuration.isOn
        let track = RoundedRectangle(cornerRadius: Metric.radius)
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: Metric.gap) {
                if showsLabel {
                    configuration.label
                }
                track
                    .fill(isOn ? Tone.strong : .muted)
                    .overlay { track.strokeBorder(isOn ? Tone.strong : .field) }
                    .overlay(alignment: isOn ? .trailing : .leading) {
                        RoundedRectangle(cornerRadius: Metric.thumbRadius)
                            .fill(isOn ? Tone.onStrong : .mutedInk)
                            .frame(width: 14, height: 14)
                            .padding(3)
                    }
                    .frame(width: 36, height: 20)
                    .animation(.easeOut(duration: 0.12), value: isOn)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : Metric.disabledOpacity)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

struct BoxCheckStyle: ToggleStyle {
    var showsLabel = true
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            HStack(spacing: Metric.gap) {
                CheckMark(isOn: configuration.isOn)
                if showsLabel {
                    configuration.label.text(.label).foregroundStyle(.ink)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .opacity(isEnabled ? 1 : Metric.disabledOpacity)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

struct CheckMark: View {
    let isOn: Bool?

    var body: some View {
        let box = RoundedRectangle(cornerRadius: Metric.radius)
        let isFilled = isOn != false
        box
            .fill(isFilled ? Tone.strong : .clear)
            .overlay { box.strokeBorder(isFilled ? Tone.strong : .field) }
            .overlay {
                if isFilled {
                    Image(systemName: isOn == nil ? "minus" : "checkmark")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(.onStrong)
                }
            }
            .frame(width: 16, height: 16)
    }
}

extension ToggleStyle where Self == BoxSwitchStyle {
    static var boxSwitch: BoxSwitchStyle { BoxSwitchStyle() }
    static var bareSwitch: BoxSwitchStyle { BoxSwitchStyle(showsLabel: false) }
}

extension ToggleStyle where Self == BoxCheckStyle {
    static var boxCheck: BoxCheckStyle { BoxCheckStyle() }
    static var bareCheck: BoxCheckStyle { BoxCheckStyle(showsLabel: false) }
}
