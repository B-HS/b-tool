import GestureCore
import SwiftUI

struct CharacterSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var isConfirmingRestore = false

    var body: some View {
        @Bindable var model = model
        let isRecognitionEnabled = model.settings.characterRecognition.isEnabled
        VStack(spacing: 0) {
            Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 8) {
                GridRow {
                    Toggle("문자 제스처 사용", isOn: $model.settings.characterRecognition.isEnabled)
                    Toggle("그리는 동안 획 보기", isOn: $model.settings.characterRecognition.showsStrokes)
                        .disabled(!isRecognitionEnabled)
                }
                GridRow {
                    Toggle("두 손가락을 벌려 그리기", isOn: $model.settings.characterRecognition.isTwoFingerDrawingEnabled)
                        .disabled(!isRecognitionEnabled)
                    Toggle("한 손가락으로 그리기", isOn: $model.settings.characterRecognition.isOneFingerDrawingEnabled)
                        .disabled(!isRecognitionEnabled)
                }
            }
            .toggleStyle(.checkbox)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            Divider()
            BindingTableEditor(table: $model.settings.characterBindings)
            Divider()
            HStack {
                Text("문자 제스처는 맨 앞에 있는 앱의 설정을 따릅니다.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("기본값 복원…") {
                    isConfirmingRestore = true
                }
            }
            .padding(12)
        }
        .confirmationDialog("문자 설정을 기본값으로 되돌릴까요?", isPresented: $isConfirmingRestore) {
            Button("기본값 복원", role: .destructive) {
                model.settings.restoreCharacterGestureDefaults()
            }
        } message: {
            Text("문자 제스처 옵션과 앱별 항목, 직접 지정한 동작이 모두 지워집니다.")
        }
    }
}

#Preview {
    CharacterSettingsView()
        .environment(PreviewAppServices.sample.makeLaunchedModel())
        .frame(width: SettingsTab.contentSize.width, height: SettingsTab.contentSize.height)
}
