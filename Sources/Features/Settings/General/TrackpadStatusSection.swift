import GestureCore
import SwiftUI

struct TrackpadStatusSection: View {
    @Environment(AppModel.self) private var model
    @State private var touchActivity = TouchActivity()

    var body: some View {
        let status = model.runtime.status
        Section("트랙패드") {
            LabeledContent("상태") {
                Text(verbatim: status.isRunning ? status.availability.localizedTitle : String(localized: "멈춤"))
                    .multilineTextAlignment(.trailing)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if case .frameworkUnavailable(let missingSymbols) = status.availability {
                Text(verbatim: missingSymbols.joined(separator: ", "))
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
            }
            ForEach(status.devices) { device in
                LabeledContent {
                    Text(verbatim: device.surface.map(Self.surfaceDescription) ?? "")
                } label: {
                    Text(device.isBuiltIn ? "내장 트랙패드" : "외장 트랙패드")
                }
            }
            LabeledContent("터치 입력") {
                Text(touchActivity.hasReceivedFrames ? "받는 중" : "아직 받지 않음")
            }
            LabeledContent("지금 닿은 손가락") {
                Text(touchActivity.fingerCount, format: .number)
                    .monospacedDigit()
            }
            LabeledContent("마지막으로 인식한 제스처") {
                Text(verbatim: status.lastRecognizedGesture.map(Self.gestureName) ?? "–")
            }
            Text("트랙패드에 손가락을 올려 숫자가 바뀌는지 확인하세요.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .task {
            for await frame in model.runtime.touchFrames() {
                var updated = touchActivity
                updated.record(frame)
                if updated != touchActivity {
                    touchActivity = updated
                }
            }
        }
    }

    private static func surfaceDescription(_ surface: TouchSurface) -> String {
        let width = surface.widthMillimeters.formatted(.number.precision(.fractionLength(0)))
        let height = surface.heightMillimeters.formatted(.number.precision(.fractionLength(0)))
        return "\(width) × \(height) mm"
    }

    private static func gestureName(_ gesture: GestureID) -> String {
        switch gesture {
        case .trackpad(let trackpadGesture):
            trackpadGesture.displayName
        case .character(let characterGesture):
            characterGesture.displayName
        }
    }
}
