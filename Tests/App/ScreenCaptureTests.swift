import AppKit
import GestureCore
import SwiftUI
import SwitcherKit
import XCTest
@testable import BTool

@MainActor
final class ScreenCaptureTests: XCTestCase {
    private static let directoryKey = "BTOOL_UI_CAPTURE_DIRECTORY"
    private static let pageSize = CGSize(width: 732, height: 615)
    private static let settleInterval: TimeInterval = 0.2

    func testCaptureEveryScreen() async throws {
        guard let path = ProcessInfo.processInfo.environment[Self.directoryKey] else {
            throw XCTSkip("Set \(Self.directoryKey) to capture every screen.")
        }
        let directory = URL(filePath: path, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let test = TestHub(gestures: .sample, hasPassword: true)
        let hub = test.hub
        await prepare(hub)
        defer { hub.sound.stop() }

        for (name, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            NSApplication.shared.appearance = NSAppearance(named: appearance)
            for (title, view) in screens(hub) {
                try capture(view, named: "\(title)-\(name)", in: directory, hub: hub)
            }
            let window = SettingsWindowController(hub: hub).loadWindow()
            for route in [SettingsRoute.general, .permissions, .about] + Tool.allCases.map(SettingsRoute.tool) {
                hub.route = route
                try capture(window, named: "0-window-\(route.name)-\(name)", in: directory)
            }
            window.orderOut(nil)
        }
        NSApplication.shared.appearance = nil
    }

    private func prepare(_ hub: ToolHub) async {
        hub.sound.store.settings.presets = [
            VolumePreset(name: "회의", volume: 0.355, hotkey: Shortcut(keyCode: 18, flags: [.control, .option])),
            VolumePreset(name: "음악", volume: 0.62),
        ]
        for tool in Tool.allCases where tool != .usage && tool != .switcher {
            hub.setEnabled(true, for: tool)
        }
        hub.switcher.store.update { $0.exceptions = [.init(bundleIDPrefix: "com.apple.finder", hide: .always)] }
        await hub.usage.state.refreshNow()
    }

    private func screens(_ hub: ToolHub) -> [(String, AnyView)] {
        var screens: [(String, AnyView)] = [("1-panel", AnyView(PanelView(closePanel: {})))]
        func add(_ name: String, _ view: some View) {
            screens.append((name, AnyView(view.frame(width: Self.pageSize.width, height: Self.pageSize.height))))
        }
        add("2-permissions", PermissionsPage())
        SoundPage.Tab.allCases.forEach { add("3-sound-\($0)", SoundPage(sound: hub.sound, tab: $0)) }
        GesturesPage.Tab.allCases.forEach { add("4-gestures-\($0)", GesturesPage(tab: $0)) }
        SwitcherPage.Tab.allCases.forEach { add("5-switcher-\($0)", SwitcherPage(tool: hub.switcher, tab: $0)) }
        add("6-arrange", ArrangePage(tool: hub.arrange))
        add("7-cursor", CursorPage(tool: hub.cursor))
        UsagePage.Tab.allCases.forEach { add("8-usage-\($0)", UsagePage(tool: hub.usage, tab: $0)) }
        add("9-display", DisplayPage(tool: hub.display))
        add("10-lock", LockPage(tool: hub.lock))
        add("11-corners", CornersPage(tool: hub.corners))
        add("12-about", AboutPage())
        let provider = hub.usage.state.providerDescriptors[2].id
        screens.append(("13-account-editor", AnyView(AccountEditorView(state: hub.usage.state, mode: .add(provider)))))
        screens.append(("14-shortcut-sheet", AnyView(ShortcutRecorderSheet { _ in })))
        screens.append(("15-lock-screen", AnyView(LockPromptView(model: LockPromptModel()).frame(width: 900, height: 560))))
        screens.append(("16-switcher", AnyView(SwitcherView(model: Self.switcherModel(.thumbnails)).frame(width: 698, height: 338))))
        screens.append(("17-switcher-titles", AnyView(SwitcherView(model: Self.switcherModel(.titles)).frame(width: 466, height: 182))))
        return screens
    }

    private static func switcherModel(_ style: AppearanceStyle) -> SwitcherViewModel {
        let model = SwitcherViewModel(thumbnails: ThumbnailStore())
        let apps = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        model.windows = ["README.md", "b-tool 설정", "", "PROCESS.md", "터미널"].enumerated().map { index, title in
            let app = apps.isEmpty ? nil : apps[index % apps.count]
            return .init(
                id: UInt32(index + 1), title: title, appName: app?.localizedName ?? "App", pid: app?.processIdentifier ?? 0,
                isMinimized: index == 2, isFullscreen: index == 3, spaceIDs: [1]
            )
        }
        model.spaceIndexes = [1: 2]
        model.appearance.style = style
        model.cellSize = Layout.cellSize(for: style, size: .medium, manualHeight: 160)
        model.columns = style == .titles ? 1 : 3
        model.selectedIndex = 1
        return model
    }

    private func capture(_ view: AnyView, named name: String, in directory: URL, hub: ToolHub) throws {
        let controller = NSHostingController(rootView: view.hubEnvironment(hub))
        controller.sizingOptions = []
        let size = controller.sizeThatFits(in: CGSize(width: 1000, height: 2000))
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentViewController = controller
        window.setContentSize(size)
        defer { window.orderOut(nil) }
        try capture(window, named: name, in: directory)
    }

    private func capture(_ window: NSWindow, named name: String, in directory: URL) throws {
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderFrontRegardless()
        RunLoop.main.run(until: Date(timeIntervalSinceNow: Self.settleInterval))
        let view = try XCTUnwrap(window.contentView?.superview ?? window.contentView)
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        try XCTUnwrap(bitmap.representation(using: .png, properties: [:])).write(to: directory.appending(path: "\(name).png"))
    }
}

private extension SettingsRoute {
    var name: String {
        switch self {
        case .general: "general"
        case .permissions: "permissions"
        case .tool(let tool): tool.rawValue
        case .about: "about"
        }
    }
}
