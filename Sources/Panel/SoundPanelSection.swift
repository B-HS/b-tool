import SwiftUI

struct SoundPanelSection: View {
    private static let nudgeStep = 0.01

    @Environment(ToolHub.self) private var hub
    @State private var draft = ""
    @FocusState private var isEditing: Bool

    private var sound: SoundModel { hub.sound }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: Metric.gap) {
                OutputDeviceMenu(sound: sound, look: .ghost)
                Spacer(minLength: 0)
                IconButton(
                    sound.audio.isMuted ? "음소거 해제" : "음소거",
                    symbol: sound.audio.isMuted ? "speaker.slash.fill" : "speaker.wave.2",
                    action: sound.audio.toggleMute
                )
                .disabled(!sound.audio.canSetMute)
                IconButton("소리 설정", symbol: "slider.horizontal.3") { hub.openSettings(.tool(.sound)) }
            }
            .padding(.leading, 4)
            .padding(.trailing, Metric.gap)
            .frame(height: Metric.subBar)
            if sound.audio.canSetVolume {
                volume
            } else {
                fixedVolume
            }
            if let error = sound.audio.lastError {
                Notice(.failure, .verbatim(error)) {
                    IconButton("닫기", symbol: "xmark", action: sound.audio.clearError)
                }
            }
            Hairline()
            if !sound.store.settings.presets.isEmpty {
                presets
                Hairline()
            }
        }
        .onAppear(perform: syncDraft)
        .onChange(of: volumeText) {
            if !isEditing {
                syncDraft()
            }
        }
        .onChange(of: isEditing) { _, isEditing in
            if !isEditing {
                syncDraft()
            }
        }
    }

    private var fixedVolume: some View {
        Text("이 장치는 Mac 에서 볼륨을 바꿀 수 없습니다. 장치의 버튼이나 리모컨으로 맞추세요.")
            .text(.note)
            .foregroundStyle(.mutedInk)
            .paragraph()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metric.side)
            .padding(.bottom, 12)
    }

    private var volume: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                TextField(text: $draft) { Text("볼륨") }
                    .textFieldStyle(.plain)
                    .text(.display, .semibold)
                    .foregroundStyle(sound.audio.isMuted || sound.audio.volume == 0 ? Tone.mutedInk : .ink)
                    .focused($isEditing)
                    .onSubmit(commit)
                    .onExitCommand { isEditing = false }
                    .fixedSize()
                    .help(Text("누르고 숫자를 적으면 그 값으로 맞춥니다."))
                Text(verbatim: "%").text(.title, .medium).foregroundStyle(.mutedInk)
                Spacer(minLength: 0)
                HStack(spacing: -Metric.line) {
                    IconButton("볼륨 낮추기", symbol: "minus", look: .outline) { nudge(-Self.nudgeStep) }
                    IconButton("볼륨 높이기", symbol: "plus", look: .outline) { nudge(Self.nudgeStep) }
                }
            }
            BoxSlider("볼륨", value: Binding { sound.audio.volume } set: { sound.audio.setVolume($0) })
        }
        .padding(.horizontal, Metric.side)
        .padding(.bottom, 12)
    }

    private var presets: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 0) {
                ForEach(sound.store.settings.presets) { preset in
                    Button {
                        sound.apply(preset)
                    } label: {
                        Hovering { isHovered in
                            HStack(spacing: 6) {
                                Text(verbatim: preset.name).text(.note, .medium).foregroundStyle(.ink)
                                Text(verbatim: preset.volumeText).text(.note, .regular, .mono).foregroundStyle(.mutedInk)
                            }
                            .padding(.horizontal, 12)
                            .frame(maxHeight: .infinity)
                            .background(isHovered ? Tone.muted.faded(0.6) : .clear)
                            .contentShape(.rect)
                        }
                    }
                    .buttonStyle(.plain)
                    .help(Text(verbatim: preset.hotkey?.displayString ?? preset.name))
                    Hairline(isVertical: true)
                }
            }
        }
        .scrollIndicators(.never)
        .frame(height: Metric.section - Metric.line)
    }

    private var volumeText: String {
        VolumeFormatter.percent(sound.audio.volume, decimals: sound.store.settings.decimals)
    }

    private func syncDraft() {
        draft = volumeText
    }

    private func commit() {
        if let value = VolumeFormatter.parsePercent(draft) {
            sound.audio.setVolume(value)
        }
        isEditing = false
        syncDraft()
    }

    private func nudge(_ step: Double) {
        sound.audio.setVolume((sound.audio.volume + step).clamped(to: 0...1))
    }
}

struct OutputDeviceMenu: View {
    let sound: SoundModel
    var look = ButtonLook.outline

    var body: some View {
        Menu {
            ForEach(devices) { device in
                Toggle(isOn: Binding { device.id == sound.audio.defaultDeviceID } set: { _ in sound.select(device) }) {
                    Label(device.name, systemImage: device.transport.symbolName)
                }
            }
            if devices.isEmpty {
                Text("출력 장치 없음")
            }
            Divider()
            Button("사운드 설정 열기", action: sound.openSoundSettings)
        } label: {
            HStack(spacing: Metric.gap) {
                Image(systemName: sound.audio.currentDevice?.transport.symbolName ?? "hifispeaker").accessibilityHidden(true)
                SelectFace(name: "출력 장치", text: .verbatim(sound.audio.deviceName))
            }
        }
        .menuStyle(.button)
        .menuIndicator(.hidden)
        .buttonStyle(.box(look))
        .fixedSize()
    }

    private var devices: [AudioDevice] {
        sound.audio.devices.filter { $0.uid != PerAppVolumeController.driverUID || sound.perApp.isEnabled }
    }
}
