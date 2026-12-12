import GestureCore
import SwiftUI

struct GestureSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var isConfirmingRestore = false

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
                Button("기본값 복원…") {
                    isConfirmingRestore = true
                }
            }
            .padding(12)
        }
        .confirmationDialog("제스처 설정을 기본값으로 되돌릴까요?", isPresented: $isConfirmingRestore) {
            Button("기본값 복원", role: .destructive) {
                model.settings.restoreTrackpadGestureDefaults()
            }
        } message: {
            Text("앱별 항목과 직접 지정한 동작이 모두 지워집니다.")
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
