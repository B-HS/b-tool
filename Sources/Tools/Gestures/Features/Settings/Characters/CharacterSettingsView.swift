import GestureCore
import SwiftUI

struct CharacterSettingsView: View {
    @Environment(GestureModel.self) private var model

    var body: some View {
        @Bindable var model = model
        let isOn = model.settings.characterRecognition.isEnabled
        VStack(spacing: 0) {
            Grid(alignment: .leading, horizontalSpacing: 32, verticalSpacing: 10) {
                GridRow {
                    Toggle("문자 제스처 사용", isOn: $model.settings.characterRecognition.isEnabled)
                    Toggle("그리는 동안 획 보기", isOn: $model.settings.characterRecognition.showsStrokes).disabled(!isOn)
                }
                GridRow {
                    Toggle("두 손가락을 벌려 그리기", isOn: $model.settings.characterRecognition.isTwoFingerDrawingEnabled)
                        .disabled(!isOn)
                    Toggle("한 손가락으로 그리기", isOn: $model.settings.characterRecognition.isOneFingerDrawingEnabled)
                        .disabled(!isOn)
                }
            }
            .toggleStyle(.boxCheck)
            .lineLimit(1)
            .padding(.horizontal, Metric.side)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.card)
            Hairline()
            BindingPage(
                table: $model.settings.characterBindings,
                clearTitle: "문자 제스처에 지정한 동작을 모두 지울까요?"
            ) {
                Text("문자 제스처는 맨 앞에 있는 앱의 설정을 따릅니다.").text(.note).foregroundStyle(.mutedInk)
            }
        }
    }
}
