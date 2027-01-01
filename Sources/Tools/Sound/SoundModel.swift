import AppKit
import Foundation
import Observation

@MainActor
@Observable
final class SoundModel {
    private static let hotkeyPrefix = "sound.preset."
    private static let wakeRefreshDelay = Duration.seconds(1)

    let audio: AudioSystem
    let store: SoundSettingsStore
    let perApp: PerAppVolumeController

    private let hotkeys: HotkeyCenter
    private(set) var isRunning = false
    @ObservationIgnored private var observers: [Task<Void, Never>] = []
    @ObservationIgnored private var wakeTask: Task<Void, Never>?

    init(hotkeys: HotkeyCenter, audio: AudioSystem = AudioSystem(), store: SoundSettingsStore = SoundSettingsStore()) {
        self.hotkeys = hotkeys
        self.audio = audio
        self.store = store
        perApp = PerAppVolumeController(audio: audio, store: store)
    }

    func start() {
        guard !isRunning else {
            return
        }
        isRunning = true
        audio.start()
        perApp.start()
        observeSystem()
        applyHotkeys()
        restoreOutputDevice()
    }

    func stop() {
        guard isRunning else {
            return
        }
        isRunning = false
        observers.forEach { $0.cancel() }
        observers = []
        wakeTask?.cancel()
        wakeTask = nil
        hotkeys.remove(prefix: Self.hotkeyPrefix)
        perApp.stop()
        audio.stop()
        store.flush()
    }

    func select(_ device: AudioDevice) {
        if perApp.isEnabled, device.uid != PerAppVolumeController.driverUID {
            perApp.setEnabled(false)
        }
        audio.select(device)
        store.settings.lastOutputDeviceUID = device.uid
    }

    func apply(_ preset: VolumePreset) {
        if let uid = preset.deviceUID, let device = audio.devices.first(where: { $0.uid == uid }) {
            select(device)
        }
        audio.setVolume(preset.volume)
    }

    func addPreset() {
        let name = String(localized: "프리셋 \(store.settings.presets.count + 1)")
        store.settings.presets.append(VolumePreset(name: name, volume: audio.volume))
        applyHotkeys()
    }

    func removePreset(id: UUID) {
        store.settings.presets.removeAll { $0.id == id }
        applyHotkeys()
    }

    func setShortcut(_ shortcut: Shortcut?, forPreset id: UUID) {
        guard let index = store.settings.presets.firstIndex(where: { $0.id == id }) else {
            return
        }
        store.settings.presets[index].hotkey = shortcut
        applyHotkeys()
    }

    func setHotkeysEnabled(_ isEnabled: Bool) {
        store.settings.hotkeysEnabled = isEnabled
        applyHotkeys()
    }

    func shortcutFailure(forPreset id: UUID) -> String? {
        hotkeys.failures[Self.hotkeyID(id)]
    }

    func openSoundSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.Sound-Settings.extension") else {
            return
        }
        NSWorkspace.shared.open(url)
    }

    func applyHotkeys() {
        hotkeys.remove(prefix: Self.hotkeyPrefix)
        guard isRunning, store.settings.hotkeysEnabled else {
            return
        }
        hotkeys.update {
            for preset in store.settings.presets {
                let id = preset.id
                hotkeys.assign(preset.hotkey, to: Self.hotkeyID(id), name: preset.name, onPress: { [weak self] in
                    self?.applyPreset(id: id)
                })
            }
        }
    }

    private static func hotkeyID(_ id: UUID) -> String {
        hotkeyPrefix + id.uuidString
    }

    private func applyPreset(id: UUID) {
        if let preset = store.settings.presets.first(where: { $0.id == id }) {
            apply(preset)
        }
    }

    private func restoreOutputDevice() {
        guard store.settings.restoreLastOutputDevice,
              let uid = store.settings.lastOutputDeviceUID,
              let device = audio.devices.first(where: { $0.uid == uid }) else {
            return
        }
        audio.select(device)
    }

    private func observeSystem() {
        let workspace = NSWorkspace.shared.notificationCenter
        observers = [NSWorkspace.didWakeNotification, NSWorkspace.sessionDidBecomeActiveNotification].map { name in
            Task { [weak self] in
                for await _ in workspace.notifications(named: name).map({ _ in () }) {
                    self?.recover()
                }
            }
        }
    }

    private func recover() {
        audio.restartMonitoring()
        perApp.refresh()
        wakeTask?.cancel()
        wakeTask = Task { [weak self] in
            try? await Task.sleep(for: Self.wakeRefreshDelay)
            guard let self, !Task.isCancelled else {
                return
            }
            self.audio.scheduleRefresh()
            self.perApp.refresh()
        }
    }
}
