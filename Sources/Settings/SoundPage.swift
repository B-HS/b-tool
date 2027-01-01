import AppKit
import SwiftUI

struct SoundPage: View {
    enum Tab: CaseIterable {
        case general
        case presets
        case apps
    }

    let sound: SoundModel
    @State var tab = Tab.general

    var body: some View {
        VStack(spacing: 0) {
            PageTabs(choices: [Choice(.general, "일반"), Choice(.presets, "프리셋"), Choice(.apps, "앱별 볼륨")], selection: $tab)
            switch tab {
            case .general: SoundGeneralTab(sound: sound)
            case .presets: SoundPresetsTab(sound: sound)
            case .apps: SoundAppsTab(sound: sound)
            }
        }
    }
}

private struct SoundGeneralTab: View {
    private static let decimalChoices = 0...3

    let sound: SoundModel

    var body: some View {
        @Bindable var store = sound.store
        PageScroll {
            SettingsSection("볼륨") {
                if sound.isRunning, !sound.audio.canSetVolume {
                    SettingsRow("지금 볼륨", hint: "이 장치는 Mac 에서 볼륨을 바꿀 수 없습니다.") {
                        Text(verbatim: "–").text(.note, .regular, .mono).foregroundStyle(.mutedInk)
                    }
                } else {
                    SettingsSlider(
                        "지금 볼륨",
                        value: Binding { sound.audio.volume } set: { sound.audio.setVolume($0) },
                        in: 0...1,
                        valueText: VolumeFormatter.percent(sound.audio.volume, decimals: store.settings.decimals)
                    )
                    .disabled(!sound.isRunning)
                }
                SettingsRow("소수점 자리", hint: "메뉴 막대와 패널에 보이는 숫자입니다.") {
                    Segments("소수점 자리", selection: $store.settings.decimals, choices: Self.decimalChoices.map {
                        Choice($0, .verbatim("\($0)"))
                    })
                    .fixedSize()
                }
            }
            SettingsSection("출력 장치") {
                SettingsRow("지금 장치") { OutputDeviceMenu(sound: sound) }
                SettingsToggle(
                    "마지막 장치로 시작",
                    hint: "b-tool 을 열 때 마지막에 고른 장치로 바꿉니다.",
                    isOn: $store.settings.restoreLastOutputDevice
                )
                SettingsRow("장치가 보이지 않을 때") {
                    Button("다시 찾기", action: sound.audio.restartMonitoring).buttonStyle(.box()).disabled(!sound.isRunning)
                }
            }
        }
    }
}

private struct SoundPresetsTab: View {
    private static let nameWidth: CGFloat = 132
    private static let valueWidth: CGFloat = 48

    let sound: SoundModel

    var body: some View {
        @Bindable var store = sound.store
        PageScroll {
            SettingsSection("프리셋", count: store.settings.presets.count) {
                if store.settings.presets.isEmpty {
                    EmptyState(
                        symbol: "square.stack.3d.up",
                        "프리셋이 없습니다.",
                        detail: "자주 쓰는 볼륨을 저장하고 단축키로 바로 맞추세요."
                    )
                    Hairline()
                }
                ForEach($store.settings.presets) { $preset in
                    row($preset)
                }
                .onMove { store.settings.presets.move(fromOffsets: $0, toOffset: $1) }
                SettingsRow("지금 볼륨으로 추가") {
                    Button("프리셋 추가", action: sound.addPreset).buttonStyle(.box())
                }
            }
            SettingsSection("단축키") {
                SettingsToggle(
                    "프리셋 단축키 사용",
                    isOn: Binding { store.settings.hotkeysEnabled } set: { sound.setHotkeysEnabled($0) }
                )
            }
        }
    }

    private func row(_ preset: Binding<VolumePreset>) -> some View {
        let id = preset.wrappedValue.id
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                TextBox("이름", text: preset.name).frame(width: Self.nameWidth)
                BoxSlider("볼륨", value: preset.volume, step: 0.005)
                Text(verbatim: preset.wrappedValue.volumeText)
                    .text(.note, .regular, .mono)
                    .foregroundStyle(.mutedInk)
                    .frame(width: Self.valueWidth, alignment: .trailing)
                ShortcutField(
                    label: "프리셋 단축키",
                    text: preset.wrappedValue.hotkey?.displayString,
                    failure: sound.shortcutFailure(forPreset: id),
                    onClear: { sound.setShortcut(nil, forPreset: id) },
                    onRecord: { sound.setShortcut($0, forPreset: id) }
                )
                .frame(width: 168, alignment: .trailing)
                IconButton("프리셋 지우기", symbol: "trash") { sound.removePreset(id: id) }
            }
            .padding(.horizontal, Metric.side)
            .frame(height: Metric.header - Metric.line)
            Hairline()
        }
        .background(.card)
    }
}

private struct SoundAppsTab: View {
    private static let iconSize: CGFloat = 22

    let sound: SoundModel
    @Environment(ToolHub.self) private var hub
    @State private var isConfirmingUninstall = false

    private var perApp: PerAppVolumeController { sound.perApp }

    var body: some View {
        PageScroll {
            if let error = perApp.lastError {
                Notice(.failure, .verbatim(error)) { IconButton("닫기", symbol: "xmark", action: perApp.clearError) }
            }
            if perApp.driverInstalled, hub.privacy.microphoneStatus != .authorized {
                Notice(.warning, "마이크 권한이 없어 소리가 나지 않을 수 있습니다.", detail: "가상 오디오 장치의 소리를 읽을 때 쓰는 권한입니다.") {
                    Button("허용하기") { hub.privacy.requestMicrophone() }.buttonStyle(.box())
                }
            }
            SettingsSection("오디오 드라이버") {
                SettingsRow(.verbatim(driverTitle), hint: "앱마다 볼륨을 다르게 하려면 가상 오디오 드라이버가 필요합니다. 관리자 암호를 묻고, 설치하는 동안 소리가 잠시 끊깁니다.") {
                    if perApp.isDriverBusy {
                        ProgressView().controlSize(.small)
                    } else if perApp.driverInstalled || perApp.driverFilesPresent {
                        Button("드라이버 제거…") { isConfirmingUninstall = true }.buttonStyle(.box(.destructive))
                    } else {
                        Button("드라이버 설치…", action: perApp.installDriver).buttonStyle(.box()).disabled(!sound.isRunning)
                    }
                }
                if perApp.driverInstalled {
                    SettingsToggle(
                        "앱별 볼륨 사용",
                        hint: "출력이 b-tool Audio 로 바뀌고, 소리는 아래에서 고른 장치로 나옵니다.",
                        isOn: Binding { perApp.isEnabled } set: { perApp.setEnabled($0) }
                    )
                    .disabled(perApp.isDriverBusy)
                    SettingsRow("소리가 나올 장치") {
                        SelectBox("소리가 나올 장치", selection: Binding {
                            perApp.monitorDevice?.uid ?? ""
                        } set: { uid in
                            perApp.realOutputDevices.first { $0.uid == uid }.map(perApp.setMonitor)
                        }, choices: perApp.realOutputDevices.map { Choice($0.uid, .verbatim($0.name)) })
                    }
                }
            }
            SettingsSection("소리를 내는 앱", count: sound.audio.processes.count) {
                if sound.audio.processes.isEmpty {
                    EmptyState(symbol: "waveform", "소리를 내는 앱이 없습니다.", detail: "앱에서 소리를 재생하면 여기에 나타납니다.")
                    Hairline()
                }
                ForEach(sound.audio.processes) { row($0) }
            }
        }
        .onAppear {
            if sound.isRunning {
                perApp.refresh()
            }
        }
        .alert("오디오 드라이버를 제거할까요?", isPresented: $isConfirmingUninstall) {
            Button("제거", role: .destructive, action: perApp.uninstallDriver)
            Button("취소", role: .cancel) {}
        } message: {
            Text("앱별 볼륨 설정도 지워집니다. 제거하는 동안 소리가 잠시 끊깁니다.")
        }
    }

    private var driverTitle: String {
        switch perApp.driverOperation {
        case .install: String(localized: "설치하는 중 (\(perApp.driverStep + 1)/6)")
        case .uninstall: String(localized: "제거하는 중 (\(perApp.driverStep + 1)/6)")
        case nil where perApp.driverInstalled: String(localized: "설치됨")
        case nil where perApp.driverFilesPresent: String(localized: "파일이 남아 있습니다")
        case nil: String(localized: "설치되지 않음")
        }
    }

    private func row(_ process: AudioProcess) -> some View {
        let isMuted = perApp.isMuted(process)
        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: icon(of: process)).resizable().frame(width: Self.iconSize, height: Self.iconSize)
                Text(verbatim: process.name)
                    .text(.label, .medium)
                    .foregroundStyle(.ink)
                    .lineLimit(1)
                    .frame(width: 160, alignment: .leading)
                BoxSlider("볼륨", value: Binding { perApp.volume(for: process) } set: { perApp.setVolume($0, for: process) })
                Text(verbatim: VolumeFormatter.percent(perApp.volume(for: process), decimals: 0))
                    .text(.note, .regular, .mono)
                    .foregroundStyle(.mutedInk)
                    .frame(width: 32, alignment: .trailing)
                IconButton(isMuted ? "음소거 해제" : "음소거", symbol: isMuted ? "speaker.slash.fill" : "speaker.wave.2") {
                    perApp.toggleMute(process)
                }
            }
            .disabled(!perApp.isEnabled || perApp.isDriverBusy)
            .padding(.horizontal, Metric.side)
            .frame(height: Metric.header - Metric.line)
            Hairline()
        }
        .background(.card)
    }

    private func icon(of process: AudioProcess) -> NSImage {
        process.appURL.map { NSWorkspace.shared.icon(forFile: $0.path) }
            ?? NSWorkspace.shared.icon(for: .applicationBundle)
    }
}
