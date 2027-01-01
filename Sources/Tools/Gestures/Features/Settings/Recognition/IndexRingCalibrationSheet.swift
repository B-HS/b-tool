import SwiftUI

struct IndexRingCalibrationSheet: View {
    private static let sheetWidth: CGFloat = 420

    @Environment(GestureModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var calibration = IndexRingDistanceCalibration()
    @State private var appliedDistance: Double?

    var body: some View {
        DialogFrame("검지·약지 간격 자동 설정", width: Self.sheetWidth) {
            VStack(alignment: .leading, spacing: 12) {
                Text(verbatim: instruction).text(.label).foregroundStyle(.ink).paragraph()
                HStack(spacing: Metric.gap) {
                    ProgressLine(
                        fraction: Double(calibration.completedTouchesInStep) / Double(IndexRingDistanceCalibration.touchesPerStep)
                    )
                    Text("\(calibration.completedTouchesInStep) / \(IndexRingDistanceCalibration.touchesPerStep)")
                        .text(.note, .regular, .mono)
                        .foregroundStyle(.mutedInk)
                }
                if let measuredDistance = calibration.measuredDistance {
                    Text("측정한 간격: \(RecognitionSettingsView.percentText(measuredDistance))")
                        .text(.lead, .semibold)
                        .foregroundStyle(.ink)
                }
                Text("측정하는 동안에는 제스처 인식이 잠시 꺼집니다.").text(.note).foregroundStyle(.mutedInk)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
        } footer: {
            Spacer(minLength: 0)
            Button("취소") { dismiss() }
                .buttonStyle(.box(size: .md))
                .keyboardShortcut(.cancelAction)
            Button("적용") {
                appliedDistance = calibration.measuredDistance
                dismiss()
            }
            .buttonStyle(.box(.strong, size: .md))
            .keyboardShortcut(.defaultAction)
            .disabled(calibration.measuredDistance == nil)
        }
        .onAppear {
            model.beginIndexRingDistanceCalibration()
        }
        .onDisappear {
            model.endIndexRingDistanceCalibration(measuredDistance: appliedDistance)
        }
        .task {
            for await frame in model.runtime.touchFrames() {
                calibration.record(frame)
                if calibration.step == .finished {
                    return
                }
            }
        }
    }

    private var instruction: String {
        switch calibration.step {
        case .indexAndMiddle:
            String(localized: "검지와 중지를 함께 트랙패드에 올렸다가 떼세요. 트랙패드의 여러 곳에서 반복합니다.")
        case .indexAndRing:
            String(localized: "이번에는 검지와 약지를 함께 올렸다가 떼세요. 트랙패드의 여러 곳에서 반복합니다.")
        case .finished:
            String(localized: "측정을 마쳤습니다. 적용을 누르면 간격을 바꿉니다.")
        }
    }
}
