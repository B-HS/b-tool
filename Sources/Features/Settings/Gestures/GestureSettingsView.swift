import GestureCore
import SwiftUI

struct GestureSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var isConfirmingClear = false

    var body: some View {
        @Bindable var model = model
        VStack(spacing: 0) {
            BindingTableEditor(table: $model.settings.trackpadBindings)
            Divider()
            HStack {
                Picker("맨 위·아래로 스크롤하는 키", selection: $model.settings.actionOptions.scrollToEdgeMethod) {
                    ForEach(ScrollToEdgeMethod.allCases, id: \.self) { method in
                        Text(verbatim: method.title).tag(method)
                    }
                }
                .fixedSize()
                Spacer()
                BindingPresetButtons()
                Button("모두 지우기…") {
                    isConfirmingClear = true
                }
                .disabled(model.settings.trackpadBindings.isEmpty)
            }
            .padding(12)
        }
        .confirmationDialog("트랙패드 제스처에 지정한 동작을 모두 지울까요?", isPresented: $isConfirmingClear) {
            Button("모두 지우기", role: .destructive) {
                model.settings.trackpadBindings = GestureBindingTable()
            }
        } message: {
            Text("모든 앱과 앱별 항목에 지정한 동작이 모두 지워집니다. 남겨 두려면 먼저 프리셋을 내보내세요.")
        }
    }
}

extension ScrollToEdgeMethod {
    var title: String {
        switch self {
        case .homeEnd:
            "Home / End"
        case .commandArrow:
            "⌘↑ / ⌘↓"
        }
    }
}

#Preview {
    GestureSettingsView()
        .environment(PreviewAppServices.sample.makeLaunchedModel())
        .frame(width: SettingsTab.contentSize.width, height: SettingsTab.contentSize.height)
}
