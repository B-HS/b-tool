import GestureCore
import SwiftUI

struct ApplicationScopeList<Gesture: BindingEditorGesture>: View {
    private let iconSize: CGFloat = 16

    @Binding var table: GestureBindingTable<Gesture>
    @Binding var selection: BindingScope?
    let onChooseApplicationFile: @MainActor () -> Void

    var body: some View {
        VStack(spacing: 0) {
            List(selection: $selection) {
                row(for: .allApplications, title: String(localized: "모든 앱")) {
                    Image(systemName: "square.grid.2x2")
                        .frame(width: iconSize, height: iconSize)
                }
                ForEach(table.applications) { application in
                    row(
                        for: .application(bundleIdentifier: application.id),
                        title: application.application.displayName
                    ) {
                        Image(nsImage: application.application.icon)
                            .resizable()
                            .frame(width: iconSize, height: iconSize)
                    }
                }
            }
            Divider()
            HStack(spacing: 2) {
                addApplicationMenu
                Button {
                    removeSelectedApplication()
                } label: {
                    Image(systemName: "minus")
                        .frame(width: iconSize, height: iconSize)
                }
                .buttonStyle(.borderless)
                .help(Text("선택한 앱 지우기"))
                .disabled(selection?.bundleIdentifier == nil)
                Spacer()
            }
            .padding(6)
        }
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
            Image(systemName: "plus")
                .frame(width: iconSize, height: iconSize)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(Text("앱 추가"))
    }

    private func row(
        for scope: BindingScope,
        title: String,
        @ViewBuilder icon: () -> some View
    ) -> some View {
        HStack(spacing: 6) {
            TriStateCheckbox(state: table.checkState(of: scope), accessibilityLabel: title) {
                table.toggleAll(in: scope)
            }
            .fixedSize()
            icon()
            Text(verbatim: title)
                .lineLimit(1)
        }
        .tag(scope)
    }

    private func removeSelectedApplication() {
        guard let bundleIdentifier = selection?.bundleIdentifier else {
            return
        }
        table.removeApplication(bundleIdentifier: bundleIdentifier)
        selection = .allApplications
    }
}
