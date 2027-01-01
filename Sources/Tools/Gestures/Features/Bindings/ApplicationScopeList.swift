import GestureCore
import SwiftUI

struct ApplicationScopeList<Gesture: BindingEditorGesture>: View {
    private let iconSize: CGFloat = 16

    @Binding var table: GestureBindingTable<Gesture>
    @Binding var selection: BindingScope?
    let onChooseApplicationFile: @MainActor () -> Void

    var body: some View {
        VStack(spacing: 0) {
            ThinScroll {
                VStack(spacing: 0) {
                    row(for: .allApplications, title: String(localized: "모든 앱")) {
                        Image(systemName: "square.grid.2x2").font(.system(size: 12))
                    }
                    ForEach(table.applications) { application in
                        row(
                            for: .application(bundleIdentifier: application.id),
                            title: application.application.displayName
                        ) {
                            Image(nsImage: application.application.icon).resizable()
                        }
                    }
                }
            }
            Hairline()
            HStack(spacing: 4) {
                addApplicationMenu
                IconButton("선택한 앱 지우기", symbol: "minus", action: removeSelectedApplication)
                    .disabled(selection?.bundleIdentifier == nil)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, Metric.gap)
            .frame(height: Metric.subBar)
        }
        .background(Tone.background)
    }

    private var addApplicationMenu: some View {
        Menu {
            let candidates = ApplicationIdentity.runningRegularApplications.filter { application in
                table.applicationBindings(for: application.bundleIdentifier) == nil
            }
            if !candidates.isEmpty {
                Section("실행 중인 앱") {
                    ForEach(candidates, id: \.bundleIdentifier) { application in
                        Button {
                            table.addApplication(application)
                            selection = .application(bundleIdentifier: application.bundleIdentifier)
                        } label: {
                            Text(verbatim: application.displayName)
                        }
                    }
                }
            }
            Button("다른 앱…", action: onChooseApplicationFile)
        } label: {
            Image(systemName: "plus").font(.system(size: 12, weight: .medium))
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(BoxButtonStyle(look: .ghost, isSquare: true))
        .fixedSize()
        .help(Text("앱 추가"))
        .accessibilityLabel(Text("앱 추가"))
    }

    private func row(for scope: BindingScope, title: String, @ViewBuilder icon: () -> some View) -> some View {
        let isSelected = selection == scope
        return VStack(spacing: 0) {
            HStack(spacing: Metric.gap) {
                Button {
                    table.toggleAll(in: scope)
                } label: {
                    CheckMark(isOn: table.checkState(of: scope).isOn).contentShape(.rect.inset(by: -6))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text("\(title) 제스처 모두 켜기"))
                Button {
                    selection = scope
                } label: {
                    HStack(spacing: 6) {
                        icon().frame(width: iconSize, height: iconSize)
                        Text(verbatim: title).text(.label, isSelected ? .medium : .regular).lineLimit(1)
                        Spacer(minLength: 0)
                    }
                    .frame(maxHeight: .infinity)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            .foregroundStyle(.ink)
            .padding(.horizontal, 12)
            .frame(height: Metric.listRow - Metric.line)
            Hairline()
        }
        .background(isSelected ? Tone.card : .clear)
    }

    private func removeSelectedApplication() {
        guard let bundleIdentifier = selection?.bundleIdentifier else {
            return
        }
        table.removeApplication(bundleIdentifier: bundleIdentifier)
        selection = .allApplications
    }
}

private extension BindingCheckState {
    var isOn: Bool? {
        switch self {
        case .on: true
        case .off: false
        case .mixed: nil
        }
    }
}
