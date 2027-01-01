import GestureCore
import SwiftUI

struct GestureSettingsView: View {
    @Environment(GestureModel.self) private var model

    var body: some View {
        @Bindable var model = model
        BindingPage(
            table: $model.settings.trackpadBindings,
            clearTitle: "트랙패드 제스처에 지정한 동작을 모두 지울까요?"
        ) {
            Text("맨 위·아래로 스크롤하는 키").text(.note).foregroundStyle(.mutedInk)
            Segments(
                "맨 위·아래로 스크롤하는 키",
                selection: $model.settings.actionOptions.scrollToEdgeMethod,
                choices: ScrollToEdgeMethod.allCases.map { Choice($0, .verbatim($0.title)) }
            )
            .fixedSize()
        }
    }
}

extension ScrollToEdgeMethod {
    var title: String {
        switch self {
        case .homeEnd: "Home / End"
        case .commandArrow: "⌘↑ / ⌘↓"
        }
    }
}

struct BindingPage<Gesture: BindingEditorGesture, Options: View>: View {
    @Binding var table: GestureBindingTable<Gesture>
    let clearTitle: LocalizedStringResource
    @ViewBuilder let options: () -> Options
    @State private var isConfirmingClear = false

    var body: some View {
        VStack(spacing: 0) {
            BindingTableEditor(table: $table)
            Hairline()
            HStack(spacing: Metric.gap) {
                options()
                Spacer(minLength: 0)
                BindingPresetButtons()
                Button("모두 지우기…") { isConfirmingClear = true }
                    .buttonStyle(.box(.destructive))
                    .disabled(table.isEmpty)
            }
            .padding(.horizontal, Metric.side)
            .frame(height: Metric.header)
            .background(.card)
        }
        .alert(Text(clearTitle), isPresented: $isConfirmingClear) {
            Button("모두 지우기", role: .destructive) { table = GestureBindingTable() }
            Button("취소", role: .cancel) {}
        } message: {
            Text("모든 앱과 앱별 항목에 지정한 동작이 모두 지워집니다. 남겨 두려면 먼저 프리셋을 내보내세요.")
        }
    }
}
