import GestureCore
import SwiftUI

struct GestureStatusView: View {
    @Environment(GestureModel.self) private var model
    @State private var touches = TouchActivity()

    var body: some View {
        @Bindable var model = model
        let status = model.runtime.status
        PageScroll {
            if case .frameworkUnavailable(let symbols) = status.availability {
                Notice(
                    .failure,
                    .verbatim(status.availability.localizedTitle),
                    detail: .verbatim(symbols.joined(separator: ", "))
                )
            }
            SettingsSection("트랙패드") {
                SettingsRow("상태") {
                    StatusText(isHealthy ? .success : .warning, .verbatim(statusTitle))
                }
                ForEach(status.devices) { device in
                    SettingsRow(device.isBuiltIn ? "내장 트랙패드" : "외장 트랙패드") {
                        value(device.surface.map(Self.describe) ?? "–")
                    }
                }
                SettingsRow("지금 닿은 손가락", hint: "트랙패드에 손가락을 올려 숫자가 바뀌는지 확인하세요.") {
                    Text(touches.fingerCount, format: .number)
                        .text(.lead, .semibold, .mono)
                        .foregroundStyle(touches.fingerCount == 0 ? Tone.mutedInk : .ink)
                }
                SettingsRow("마지막으로 인식한 제스처") {
                    value(status.lastRecognizedGesture.map(Self.name) ?? "–")
                }
                SettingsToggle(
                    "제스처 인식",
                    hint: "끄면 바인딩은 그대로 두고 인식만 멈춥니다.",
                    isOn: $model.settings.isTrackpadEnabled
                )
            }
            conflicts
            SettingsSection("진단") {
                SettingsRow("로그 수준", hint: "문제를 살펴볼 때만 올리세요.") {
                    Segments("로그 수준", selection: $model.settings.preferences.logLevel, choices: LogLevel.allCases.map {
                        Choice($0, $0.label)
                    })
                    .fixedSize()
                }
            }
        }
        .task {
            for await frame in model.runtime.touchFrames() {
                var updated = touches
                updated.record(frame)
                if updated != touches {
                    touches = updated
                }
            }
        }
    }

    private var conflicts: some View {
        let conflicts = model.runtime.systemGestureConflicts
        return SettingsSection("시스템 제스처와 겹침", count: conflicts.count) {
            ForEach(conflicts) { conflict in
                SettingsRow(
                    .verbatim(conflict.systemGesture.localizedTitle),
                    hint: .verbatim(conflict.gestures.map(\.displayName).joined(separator: ", "))
                ) {
                    StatusText(.warning, "겹침")
                }
            }
            SettingsRow(
                conflicts.isEmpty ? "겹치는 제스처가 없습니다." : "한쪽을 끄거나 동작을 바꾸세요.",
                hint: "시스템 제스처는 macOS 설정에서만 끌 수 있습니다."
            ) {
                Button("트랙패드 설정 열기") { model.runtime.openTrackpadSettings() }.buttonStyle(.box())
            }
        }
    }

    private var isHealthy: Bool {
        let status = model.runtime.status
        return status.isRunning && status.availability == .available
    }

    private var statusTitle: String {
        let status = model.runtime.status
        return status.isRunning ? status.availability.localizedTitle : String(localized: "멈춤")
    }

    private func value(_ text: String) -> some View {
        Text(verbatim: text).text(.label).foregroundStyle(.mutedInk)
    }

    private static func describe(_ surface: TouchSurface) -> String {
        let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0))
        return "\(surface.widthMillimeters.formatted(style)) × \(surface.heightMillimeters.formatted(style)) mm"
    }

    private static func name(_ gesture: GestureID) -> String {
        switch gesture {
        case .trackpad(let gesture): gesture.displayName
        case .character(let gesture): gesture.displayName
        }
    }
}

extension LogLevel {
    var label: LocalizedStringResource {
        switch self {
        case .quiet: "오류만"
        case .standard: "기본"
        case .info: "자세히"
        case .debug: "디버그"
        }
    }
}
