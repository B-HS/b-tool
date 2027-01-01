import DisplayKit
import SwiftUI
import SwitcherKit

struct PanelToolRow: View {
    private static let iconWidth: CGFloat = 20

    let tool: Tool
    let closePanel: () -> Void
    @Environment(ToolHub.self) private var hub
    @AppStorage("panel.showsDisplays") private var showsDisplays = false

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button {
                    hub.openSettings(.tool(tool))
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: tool.symbol)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(isOn ? Tone.ink : .mutedInk)
                            .frame(width: Self.iconWidth)
                        Text(tool.title)
                            .text(.label, .medium)
                            .foregroundStyle(isOn ? Tone.ink : .mutedInk)
                        Spacer(minLength: 0)
                        detail
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help(Text(tool.summary))
                if tool == .display, isOn {
                    IconButton(
                        showsDisplays ? "디스플레이 접기" : "디스플레이 펼치기",
                        symbol: showsDisplays ? "chevron.up" : "chevron.down",
                        size: .xs
                    ) {
                        showsDisplays.toggle()
                    }
                }
                accessory
            }
            .padding(.horizontal, Metric.side)
            .frame(height: Metric.subBar - Metric.line)
            Hairline()
            if tool == .display, isOn, showsDisplays {
                ForEach(hub.display.displays) { DisplayRotationRow(display: $0, isCompact: true) }
            }
        }
        .background(.card)
    }

    private var isOn: Bool {
        !tool.hasSwitch || hub.isEnabled(tool)
    }

    @ViewBuilder
    private var detail: some View {
        switch tool {
        case .gestures where hub.isEnabled(tool) && hub.gestures.activityStatus.needsAttention:
            warning(.verbatim(hub.gestures.activityStatus.localizedTitle))
        case .switcher where isOn:
            if let profile = hub.switcher.store.settings.profiles.first(where: \.enabled) {
                KeyCaps(text: profile.triggerText)
            }
        case .cursor where isOn:
            shortcut(hub.cursor.settings.shortcut.displayString, failure: hub.cursor.shortcutFailure)
        case .lock where isOn && hub.lock.hasPassword:
            shortcut(hub.lock.shortcut.displayString, failure: hub.lock.shortcutFailure)
        case .corners:
            Text(hub.corners.state.label).text(.note).foregroundStyle(.mutedInk)
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var accessory: some View {
        switch tool {
        case .corners:
            Image(systemName: "chevron.right").font(.system(size: 9, weight: .semibold)).foregroundStyle(.mutedInk)
        case .lock where hub.isEnabled(.lock):
            Button(hub.lock.hasPassword ? "잠그기" : "암호 정하기") {
                if hub.lock.hasPassword {
                    closePanel()
                    hub.lock.lock()
                } else {
                    hub.openSettings(.tool(.lock))
                }
            }
            .buttonStyle(.box(size: .xs))
        default:
            Toggle(isOn: Binding { hub.isEnabled(tool) } set: { hub.setEnabled($0, for: tool) }) {
                Text(tool.title)
            }
            .toggleStyle(.bareSwitch)
        }
    }

    @ViewBuilder
    private func shortcut(_ text: String, failure: String?) -> some View {
        if let failure {
            warning(.verbatim(failure))
        } else {
            KeyCaps(text: text)
        }
    }

    private func warning(_ text: LocalizedStringResource) -> some View {
        Image(systemName: "exclamationmark.triangle")
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.warning)
            .help(Text(text))
            .accessibilityLabel(Text(text))
    }
}

extension ShortcutProfile {
    var triggerText: String {
        Shortcut(keyCode: UInt32(nextKey), flags: NSEvent.ModifierFlags(rawValue: holdModifiers.rawValue)).displayString
    }
}
