import GestureCore
import SwiftUI

struct BindingList<Gesture: BindingEditorGesture>: View {
    private let pickerWidth: CGFloat = 230

    @Binding var table: GestureBindingTable<Gesture>
    let scope: BindingScope
    let onRequestCustomAction: @MainActor (CustomActionRequest<Gesture>) -> Void

    var body: some View {
        Form {
            if table.isEmpty {
                Section {
                    Text("아직 지정한 동작이 없습니다. 제스처마다 동작을 고르거나 프리셋을 가져오세요.")
                        .foregroundStyle(.secondary)
                }
            }
            if let bundleIdentifier = scope.bundleIdentifier {
                Section {
                    row(
                        isEnabled: Binding {
                            table.applicationBindings(for: bundleIdentifier)?.unassignedGestures?.isEnabled ?? false
                        } set: { isEnabled in
                            table.setUnassignedGesturesEnabled(isEnabled, inApplication: bundleIdentifier)
                        },
                        canToggle: true,
                        title: String(localized: "지정하지 않은 모든 제스처"),
                        summary: String(localized: "켜면 이 앱에서 따로 지정하지 않은 제스처는 모든 앱 설정을 따르지 않고 아무 동작도 하지 않습니다.")
                    ) {
                        Text(verbatim: GestureAction.none.localizedTitle)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            ForEach(Gesture.editorSections) { section in
                Section(section.title) {
                    ForEach(section.gestures, id: \.self) { gesture in
                        gestureRow(gesture)
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func gestureRow(_ gesture: Gesture) -> some View {
        let binding = table.binding(for: gesture, in: scope)
        let options = ActionPickerOptions(gesture: gesture.gestureID, scope: scope)
        return row(
            isEnabled: Binding {
                binding?.isEnabled ?? false
            } set: { isEnabled in
                table.setBindingEnabled(isEnabled, for: gesture, in: scope)
            },
            canToggle: binding != nil,
            title: gesture.displayName,
            summary: gesture.summary
        ) {
            ActionPicker(title: gesture.displayName, options: options, current: options.choice(for: binding)) { choice in
                guard case .requestCustom(let kind) = choice else {
                    table.select(choice, for: gesture, in: scope)
                    return
                }
                onRequestCustomAction(CustomActionRequest(kind: kind, gesture: gesture, scope: scope))
            }
        }
    }

    private func row(
        isEnabled: Binding<Bool>,
        canToggle: Bool,
        title: String,
        summary: String?,
        @ViewBuilder action: () -> some View
    ) -> some View {
        HStack(spacing: 10) {
            Toggle(isOn: isEnabled) {
                Text(verbatim: title)
            }
            .toggleStyle(.checkbox)
            .labelsHidden()
            .disabled(!canToggle)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: title)
                if let summary {
                    Text(verbatim: summary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            action()
                .frame(width: pickerWidth, alignment: .trailing)
        }
    }
}
