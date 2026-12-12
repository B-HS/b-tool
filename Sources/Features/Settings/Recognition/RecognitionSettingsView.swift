import GestureCore
import SwiftUI

struct RecognitionSettingsView: View {
    private static let tapDurationStep = 0.03
    private static let sensitivityStep = 6.0 / 9.0
    private static let indexRingDistanceStep = 0.01

    @Environment(AppModel.self) private var model
    @State private var isConfirmingRestore = false
    @State private var isCalibrating = false

    var body: some View {
        @Bindable var model = model
        let recognition = model.settings.recognition
        VStack(spacing: 0) {
            Form {
                Section {
                    Slider(
                        value: $model.settings.recognition.tapDuration,
                        in: RecognitionParameters.tapDurationRange,
                        step: Self.tapDurationStep
                    ) {
                        Text("탭 시간")
                        Text("\(Self.secondsText(recognition.tapDuration)) · 이 시간 안에 손가락을 떼야 탭으로 인식합니다.")
                    } minimumValueLabel: {
                        Text("짧게")
                    } maximumValueLabel: {
                        Text("길게")
                    }
                    Slider(
                        value: $model.settings.recognition.sensitivity,
                        in: RecognitionParameters.sensitivityRange,
                        step: Self.sensitivityStep
                    ) {
                        Text("민감도")
                        Text("\(recognition.sensitivity.formatted(.number.precision(.fractionLength(1)))) · 높을수록 더 세게 탭해야 합니다.")
                    } minimumValueLabel: {
                        Text("부드럽게")
                    } maximumValueLabel: {
                        Text("세게")
                    }
                    Picker("쓰는 손", selection: $model.settings.recognition.handedness) {
                        Text("오른손").tag(Handedness.right)
                        Text("왼손").tag(Handedness.left)
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    Slider(
                        value: $model.settings.recognition.indexRingDistance,
                        in: RecognitionParameters.indexRingDistanceRange,
                        step: Self.indexRingDistanceStep
                    ) {
                        Text("검지·약지 간격")
                        Text("\(Self.percentText(recognition.indexRingDistance)) · 두 손가락 그리기와 One-Fix 탭을 가르는 기준이고, Two-Fix 밀기와 세 손가락 핀치의 거리에도 쓰입니다.")
                    } minimumValueLabel: {
                        Text("가깝게")
                    } maximumValueLabel: {
                        Text("멀게")
                    }
                    HStack {
                        Spacer()
                        Button("초기화") {
                            model.settings.recognition.indexRingDistance = RecognitionParameters.defaultIndexRingDistance
                        }
                        Button("자동 설정…") {
                            isCalibrating = true
                        }
                    }
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                Button("기본값 복원…") {
                    isConfirmingRestore = true
                }
            }
            .padding(12)
        }
        .sheet(isPresented: $isCalibrating) {
            IndexRingCalibrationSheet()
        }
        .confirmationDialog("인식 설정을 기본값으로 되돌릴까요?", isPresented: $isConfirmingRestore) {
            Button("기본값 복원", role: .destructive) {
                model.settings.restoreRecognitionDefaults()
            }
        }
    }

    private static func secondsText(_ seconds: Double) -> String {
        Measurement(value: seconds, unit: UnitDuration.seconds).formatted(
            .measurement(width: .abbreviated, usage: .asProvided, numberFormatStyle: .number.precision(.fractionLength(2)))
        )
    }

    static func percentText(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)))
    }
}

#Preview {
    RecognitionSettingsView()
        .environment(PreviewAppServices.sample.makeLaunchedModel())
        .frame(width: SettingsTab.contentSize.width, height: SettingsTab.contentSize.height)
}
