import SwiftUI

struct IndexRingCalibrationSheet: View {
    private static let sheetWidth: CGFloat = 420

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var calibration = IndexRingDistanceCalibration()
    @State private var appliedDistance: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("검지·약지 간격 자동 설정")
                .font(.headline)
            Text(verbatim: instruction)
                .fixedSize(horizontal: false, vertical: true)
            ProgressView(
                value: Double(calibration.completedTouchesInStep),
                total: Double(IndexRingDistanceCalibration.touchesPerStep)
            )
            Text("\(calibration.completedTouchesInStep) / \(IndexRingDistanceCalibration.touchesPerStep)")
                .monospacedDigit()
                .foregroundStyle(.secondary)
            if let measuredDistance = calibration.measuredDistance {
                Text("측정한 간격: \(RecognitionSettingsView.percentText(measuredDistance))")
                    .font(.title3)
            }
            Text("측정하는 동안에는 제스처 인식이 잠시 꺼집니다.")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("취소", role: .cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("적용") {
                    appliedDistance = calibration.measuredDistance
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(calibration.measuredDistance == nil)
            }
        }
        .padding(20)
        .frame(width: Self.sheetWidth)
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
