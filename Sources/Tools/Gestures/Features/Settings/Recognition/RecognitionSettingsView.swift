import GestureCore
import SwiftUI

struct RecognitionSettingsView: View {
    private static let tapDurationStep = 0.03
    private static let sensitivityStep = 6.0 / 9.0
    private static let indexRingDistanceStep = 0.01

    @Environment(GestureModel.self) private var model
    @State private var isConfirmingRestore = false
    @State private var isCalibrating = false

    var body: some View {
        @Bindable var model = model
        let recognition = model.settings.recognition
        PageScroll {
            SettingsSection("탭") {
                SettingsSlider(
                    "탭 시간",
                    hint: "이 시간 안에 손가락을 떼야 탭으로 인식합니다.",
                    value: $model.settings.recognition.tapDuration,
                    in: RecognitionParameters.tapDurationRange,
                    step: Self.tapDurationStep,
                    valueText: Self.secondsText(recognition.tapDuration)
                )
                SettingsSlider(
                    "민감도",
                    hint: "높을수록 더 세게 탭해야 합니다.",
                    value: $model.settings.recognition.sensitivity,
                    in: RecognitionParameters.sensitivityRange,
                    step: Self.sensitivityStep,
                    valueText: recognition.sensitivity.formatted(.number.precision(.fractionLength(1)))
                )
            }
            SettingsSection("손") {
                SettingsRow("쓰는 손") {
                    Segments("쓰는 손", selection: $model.settings.recognition.handedness, choices: [
                        Choice(.left, "왼손"), Choice(.right, "오른손"),
                    ])
                    .fixedSize()
                }
                SettingsSlider(
                    "검지·약지 간격",
                    hint: "두 손가락 그리기와 One-Fix 탭을 가르는 기준입니다. Two-Fix 밀기와 세 손가락 핀치에도 쓰입니다.",
                    value: $model.settings.recognition.indexRingDistance,
                    in: RecognitionParameters.indexRingDistanceRange,
                    step: Self.indexRingDistanceStep,
                    valueText: Self.percentText(recognition.indexRingDistance)
                )
                SettingsRow("손에 맞춰 간격 재기", hint: "손가락을 몇 번 올렸다 떼면 간격을 알아서 정합니다.") {
                    Button("자동 설정…") { isCalibrating = true }.buttonStyle(.box())
                }
            }
            SettingsSection("초기화") {
                SettingsRow("인식 설정을 기본값으로", hint: "지정한 동작은 지우지 않습니다.") {
                    Button("기본값 복원…") { isConfirmingRestore = true }.buttonStyle(.box(.destructive))
                }
            }
        }
        .sheet(isPresented: $isCalibrating) { IndexRingCalibrationSheet() }
        .alert("인식 설정을 기본값으로 되돌릴까요?", isPresented: $isConfirmingRestore) {
            Button("기본값 복원", role: .destructive) { model.settings.restoreRecognitionDefaults() }
            Button("취소", role: .cancel) {}
        }
    }

    private static func secondsText(_ seconds: Double) -> String {
        Measurement(value: seconds, unit: UnitDuration.seconds).formatted(
            .measurement(width: .narrow, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(2)))
        )
    }

    static func percentText(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)))
    }
}
