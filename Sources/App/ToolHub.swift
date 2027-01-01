import AppKit
import GestureEngine
import LockKit
import Observation
import SwitcherKit

@MainActor
@Observable
final class ToolHub {
    let preferences: HubPreferences
    let permission: any AccessibilityPermissionControlling
    let launchAtLogin: any LaunchAtLoginControlling
    let privacy = PrivacyAccess()
    let legacy = LegacyAppMonitor()
    let hotkeys: HotkeyCenter
    let sound: SoundModel
    let gestures: GestureModel
    let switcher: SwitcherTool
    let arrange: ArrangeTool
    let cursor: CursorTool
    let usage: UsageTool
    let display: DisplayTool
    let lock: LockTool
    let corners: CornersTool

    var route = SettingsRoute.general
    @ObservationIgnored var onOpenSettings: (() -> Void)?
    @ObservationIgnored private var permissionTask: Task<Void, Never>?

    init(
        preferences: HubPreferences,
        launchAtLogin: any LaunchAtLoginControlling,
        gestureServices: GestureServices,
        hotkeys: HotkeyCenter = HotkeyCenter(),
        soundStore: SoundSettingsStore = SoundSettingsStore(),
        switcherStore: PreferenceStore = PreferenceStore(),
        cursorSettings: CursorSettings = CursorSettings(),
        usage: UsageTool = UsageTool(),
        display: DisplayTool = DisplayTool(),
        passwords: any PasswordStoring = KeychainPasswordStore(),
        lockStore: any SettingsStoring = UserDefaultsSettingsStore(),
        lockSurface: (any LockSurfacing)? = nil,
        corners: CornersTool = CornersTool(),
        defaults: UserDefaults = .standard
    ) {
        self.preferences = preferences
        self.launchAtLogin = launchAtLogin
        self.hotkeys = hotkeys
        self.usage = usage
        self.display = display
        self.corners = corners
        permission = gestureServices.permission
        gestures = GestureModel(services: gestureServices)
        sound = SoundModel(hotkeys: hotkeys, store: soundStore)
        switcher = SwitcherTool(store: switcherStore)
        arrange = ArrangeTool(hotkeys: hotkeys, defaults: defaults)
        cursor = CursorTool(hotkeys: hotkeys, settings: cursorSettings)
        lock = LockTool(hotkeys: hotkeys, passwords: passwords, store: lockStore, surface: lockSurface)
        connect()
    }

    static func live(presenter: GestureFeedbackOverlay) -> ToolHub {
        let preferences = HubPreferences()
        if !preferences.didImportLegacySettings {
            let legacyImport = LegacyImport()
            legacyImport.run()
            if legacyImport.hasUsageAccounts {
                preferences.setEnabled(true, for: .usage)
            }
            preferences.didImportLegacySettings = true
        }
        return ToolHub(
            preferences: preferences,
            launchAtLogin: LaunchAtLoginController(),
            gestureServices: GestureServices(
                settings: JSONSettingsStore(),
                runtime: GestureRuntime(presenter: presenter) { TrackpadGestureRecognizer(configuration: $0) },
                permission: AccessibilityPermissionMonitor()
            )
        )
    }

    var needsAccessibility: Bool {
        permission.state == .notGranted && [Tool.gestures, .switcher, .arrange].contains(where: isEnabled)
    }

    func launch() {
        permission.refresh()
        launchAtLogin.refresh()
        legacy.start()
        gestures.load()
        for tool in Tool.allCases where isEnabled(tool) {
            start(tool)
        }
        permissionTask = Task { [weak self] in
            let states = Observations<AccessibilityPermissionState, Never>.untilFinished { [weak self] in
                guard let self else {
                    return .finish
                }
                return .next(self.permission.state)
            }
            for await _ in states {
                self?.updateSwitcher()
            }
        }
    }

    func shutdown() {
        permissionTask?.cancel()
        legacy.stop()
        Tool.allCases.forEach(stop)
    }

    func isEnabled(_ tool: Tool) -> Bool {
        preferences.isEnabled(tool)
    }

    func setEnabled(_ isEnabled: Bool, for tool: Tool) {
        preferences.setEnabled(isEnabled, for: tool)
        if isEnabled {
            start(tool)
        } else {
            stop(tool)
        }
    }

    func openSettings(_ route: SettingsRoute) {
        self.route = route
        onOpenSettings?()
    }

    private func connect() {
        hotkeys.onRecordingChange = { [weak self] in self?.switcher.setRecording($0) }
        lock.onLockChange = { [weak self] in self?.setInputSuspended($0) }
        lock.onLockFailure = { [weak self] in self?.openSettings(.tool(.lock)) }
        usage.onOpenAccounts = { [weak self] in self?.openSettings(.tool(.usage)) }
        usage.onHide = { [weak self] in self?.setEnabled(false, for: .usage) }
    }

    private func setInputSuspended(_ isSuspended: Bool) {
        hotkeys.isPaused = isSuspended
        gestures.isSuspended = isSuspended
        switcher.isSuspended = isSuspended
        cursor.hide()
    }

    private func start(_ tool: Tool) {
        switch tool {
        case .sound: sound.start()
        case .gestures: gestures.start()
        case .switcher: updateSwitcher()
        case .arrange: arrange.start()
        case .cursor: cursor.start()
        case .usage: usage.start()
        case .display: display.start()
        case .lock: lock.start()
        case .corners: corners.refresh()
        }
    }

    private func stop(_ tool: Tool) {
        switch tool {
        case .sound: sound.stop()
        case .gestures: gestures.stop()
        case .switcher: switcher.stop()
        case .arrange: arrange.stop()
        case .cursor: cursor.stop()
        case .usage: usage.stop()
        case .display: display.stop()
        case .lock: lock.stop()
        case .corners: break
        }
    }

    private func updateSwitcher() {
        if isEnabled(.switcher), permission.state == .granted {
            switcher.start()
        } else {
            switcher.stop()
        }
    }
}

enum SettingsRoute: Hashable {
    case general
    case permissions
    case tool(Tool)
    case about

    var title: LocalizedStringResource {
        switch self {
        case .general: "일반"
        case .permissions: "권한"
        case .tool(let tool): tool.title
        case .about: "정보"
        }
    }

    var summary: LocalizedStringResource {
        switch self {
        case .general: "앱을 여는 방법과 메뉴 막대를 정합니다."
        case .permissions: "도구마다 필요한 macOS 권한입니다."
        case .tool(let tool): tool.summary
        case .about: "버전과 만든 것을 봅니다."
        }
    }

    var symbol: String {
        switch self {
        case .general: "gearshape"
        case .permissions: "hand.raised"
        case .tool(let tool): tool.symbol
        case .about: "info.circle"
        }
    }
}
