import AppKit
import Observation

@MainActor
@Observable
final class CursorTool {
    private static let hotkeyID = "cursor.show"
    private static let previewDuration = Duration.seconds(2)

    let settings: CursorSettings
    private let hotkeys: HotkeyCenter
    @ObservationIgnored private lazy var overlay = CursorOverlayController(settings: settings)
    @ObservationIgnored private var previewTask: Task<Void, Never>?
    private(set) var isRunning = false

    init(hotkeys: HotkeyCenter, settings: CursorSettings = CursorSettings()) {
        self.hotkeys = hotkeys
        self.settings = settings
    }

    var shortcutFailure: String? {
        hotkeys.failures[Self.hotkeyID]
    }

    func start() {
        guard !isRunning else {
            return
        }
        isRunning = true
        applyHotkey()
    }

    func stop() {
        isRunning = false
        hotkeys.remove(prefix: Self.hotkeyID)
        hide()
    }

    func setShortcut(_ shortcut: Shortcut) {
        settings.shortcut = shortcut
        applyHotkey()
    }

    func preview() {
        previewTask?.cancel()
        overlay.show()
        previewTask = Task { [weak self] in
            try? await Task.sleep(for: Self.previewDuration)
            if !Task.isCancelled {
                self?.overlay.hide()
            }
        }
    }

    func hide() {
        previewTask?.cancel()
        previewTask = nil
        overlay.hide()
    }

    private func applyHotkey() {
        guard isRunning else {
            return
        }
        hotkeys.assign(
            settings.shortcut,
            to: Self.hotkeyID,
            name: String(localized: Tool.cursor.title),
            onPress: { [weak self] in
                self?.previewTask?.cancel()
                self?.overlay.show()
            },
            onRelease: { [weak self] in
                self?.hide()
            }
        )
    }
}
