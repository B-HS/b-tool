import SwiftUI

struct SettingsView: View {
    @Environment(ToolHub.self) private var hub

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar().frame(width: Metric.sidebar)
            Hairline(isVertical: true)
            VStack(spacing: 0) {
                header
                Hairline()
                page.id(hub.route)
            }
        }
        .background(Tone.background)
        .ignoresSafeArea()
    }

    private var header: some View {
        HStack(spacing: Metric.gap) {
            Text(hub.route.title).text(.lead, .semibold).foregroundStyle(.ink).accessibilityAddTraits(.isHeader)
            Text(hub.route.summary).text(.note).foregroundStyle(.mutedInk).lineLimit(1)
            Spacer(minLength: 0)
            if case .tool(let tool) = hub.route, tool.hasSwitch {
                Toggle(isOn: Binding { hub.isEnabled(tool) } set: { hub.setEnabled($0, for: tool) }) {
                    Text(hub.isEnabled(tool) ? "켜짐" : "꺼짐").text(.note, .medium).foregroundStyle(.mutedInk)
                }
                .toggleStyle(.boxSwitch)
            }
        }
        .padding(.horizontal, Metric.side)
        .frame(height: Metric.header - Metric.line)
        .background(.card)
        .gesture(WindowDragGesture())
    }

    @ViewBuilder
    private var page: some View {
        switch hub.route {
        case .general: GeneralPage()
        case .permissions: PermissionsPage()
        case .tool(.sound): SoundPage(sound: hub.sound)
        case .tool(.gestures): GesturesPage()
        case .tool(.switcher): SwitcherPage(tool: hub.switcher)
        case .tool(.arrange): ArrangePage(tool: hub.arrange)
        case .tool(.cursor): CursorPage(tool: hub.cursor)
        case .tool(.usage): UsagePage(tool: hub.usage)
        case .tool(.display): DisplayPage(tool: hub.display)
        case .tool(.lock): LockPage(tool: hub.lock)
        case .tool(.corners): CornersPage(tool: hub.corners)
        case .about: AboutPage()
        }
    }
}

struct PageTabs<Value: Hashable>: View {
    let choices: [Choice<Value>]
    @Binding var selection: Value

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                TabStrip(choices: choices, selection: $selection)
                Spacer(minLength: 0)
            }
            .frame(height: Metric.subBar - Metric.line)
            .background(Tone.background)
            Hairline()
        }
    }
}

private struct SettingsSidebar: View {
    @Environment(ToolHub.self) private var hub

    var body: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: Metric.header - Metric.line).contentShape(.rect).gesture(WindowDragGesture())
            Hairline()
            HStack {
                Text(verbatim: "b-tool").text(.label, .semibold).foregroundStyle(.ink)
                Spacer(minLength: 0)
                Text(verbatim: AppVersion.short).text(.note, .regular, .mono).foregroundStyle(.mutedInk)
            }
            .padding(.horizontal, Metric.side)
            .frame(height: Metric.subBar - Metric.line)
            Hairline()
            ScrollView {
                VStack(spacing: 0) {
                    row(.general)
                    row(.permissions, needsAttention: hub.needsAccessibility)
                    Hairline()
                    ForEach(Tool.allCases) { row(.tool($0)) }
                    Hairline()
                    row(.about)
                }
            }
            .scrollIndicators(.never)
        }
        .background(.sidebar)
    }

    private func row(_ route: SettingsRoute, needsAttention: Bool = false) -> some View {
        let isSelected = hub.route == route
        return Button {
            hub.route = route
        } label: {
            Hovering { isHovered in
                HStack(spacing: 10) {
                    Image(systemName: route.symbol).font(.system(size: 12, weight: .medium)).frame(width: 18)
                    Text(route.title).text(.label, isSelected ? .semibold : .regular)
                    Spacer(minLength: 0)
                    if needsAttention {
                        Image(systemName: "exclamationmark.triangle")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.warning)
                    } else if case .tool(let tool) = route, tool.hasSwitch, !hub.isEnabled(tool) {
                        Text("꺼짐").text(.note).foregroundStyle(.mutedInk)
                    }
                }
                .foregroundStyle(isSelected ? Tone.onSidebarAccent : .sidebarInk)
                .padding(.horizontal, Metric.side)
                .frame(height: Metric.navRow)
                .background(isSelected ? Tone.sidebarAccent : isHovered ? .sidebarAccent.faded(0.5) : .clear)
                .contentShape(.rect)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
