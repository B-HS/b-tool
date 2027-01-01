import AppKit
import GestureCore
import SwiftUI
import UniformTypeIdentifiers
import XCTest
@testable import BTool

@MainActor
final class BindingPanelTests: XCTestCase {
    private static let environmentKey = "BTOOL_UI_PANEL_CHECK"
    private static let enhancedUserInterfaceKey = "accessibilityEnhancedUserInterface"
    private static let panelStateKeyPrefixes = ["NSNav", "NSOSP"]
    private static let panelStartDirectoryKey = "NSOSPLastRootDirectory"
    private static let buttonRole = NSAccessibility.Role.button.rawValue
    private static let menuButtonRole = NSAccessibility.Role.menuButton.rawValue
    private static let cancelKeyEquivalent = "\u{1b}"
    private static let maximumAccessibilityDepth = 40
    private static let timeout: TimeInterval = 10
    private static let windowFrame = NSRect(x: 0, y: 0, width: 900, height: 620)
    private static let pollInterval = Duration.milliseconds(20)

    private var pendingMenuItemTitle: String?
    private var trackingMenus: [NSMenu] = []

    func testEveryFilePanelAndDialogOpensFromTheSettingsWindow() async throws {
        guard ProcessInfo.processInfo.environment[Self.environmentKey] != nil else {
            throw XCTSkip("Set \(Self.environmentKey) to open the system file panels on the screen.")
        }
        let restoreProcessState = prepareProcessForPanels(startingIn: try makeTemporaryDirectory())
        defer {
            restoreProcessState()
        }
        let notificationCenter = NotificationCenter.default
        notificationCenter.addObserver(self, selector: #selector(menuDidBeginTracking(_:)), name: NSMenu.didBeginTrackingNotification, object: nil)
        notificationCenter.addObserver(self, selector: #selector(menuDidEndTracking(_:)), name: NSMenu.didEndTrackingNotification, object: nil)
        defer {
            notificationCenter.removeObserver(self)
            trackingMenus.forEach { $0.cancelTracking() }
        }
        let model = PreviewGestureServices.sample.makeLaunchedModel()
        let window = NSWindow(contentRect: Self.windowFrame, styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let show = { (view: AnyView) in
            window.contentView = NSHostingView(rootView: AnyView(view.environment(model).environment(HotkeyCenter(registrar: FakeHotkeyRegistrar()))))
        }
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderFrontRegardless()
        defer {
            if let sheet = window.attachedSheet {
                window.endSheet(sheet)
            }
            window.orderOut(nil)
        }

        show(AnyView(CharacterSettingsView()))
        try await checkEveryFilePanelOpensAndCloses(in: window, rowGestureName: CharacterGesture.editorSections[0].gestures[0].displayName)
        show(AnyView(GestureSettingsView()))
        try await checkEveryFilePanelOpensAndCloses(in: window, rowGestureName: TrackpadGesture.editorSections[0].gestures[0].displayName)
        try await checkClearAllAsksFirst(in: window, model: model)
    }

    private func checkEveryFilePanelOpensAndCloses(in window: NSWindow, rowGestureName: String) async throws {
        let importTitle = String(localized: "프리셋 가져오기…")
        try await press(buttonLabeled: importTitle, in: window)
        try await expectFilePanel(in: window, allowing: [.json])

        try await press(buttonLabeled: String(localized: "프리셋 내보내기…"), in: window)
        try await expectFilePanel(in: window, allowing: [.json], named: String(localized: "b-tool 제스처 프리셋"))

        try await choose(String(localized: "다른 앱…"), fromMenuOf: element(role: Self.menuButtonRole, label: String(localized: "앱 추가"), in: window))
        try await expectFilePanel(in: window, allowing: [.application])

        for (kind, contentTypes) in [(CustomActionKind.launchApplication, [UTType.application]), (.openFile, [.item, .folder])] {
            let picker = try await element(role: Self.menuButtonRole, label: rowGestureName, in: window)
            let shownAction = Self.accessibilityString("accessibilityValue", of: picker)
            try await choose(kind.localizedMenuTitle, fromMenuOf: picker)
            try await expectFilePanel(in: window, allowing: contentTypes)
            let pickerAfterCancel = try await element(role: Self.menuButtonRole, label: rowGestureName, in: window)
            XCTAssertEqual(
                Self.accessibilityString("accessibilityValue", of: pickerAfterCancel),
                shownAction,
                "\(rowGestureName) must show its action again after cancelling."
            )
        }

        try await press(buttonLabeled: importTitle, in: window)
        try await expectFilePanel(in: window, allowing: [.json])
    }

    private func checkClearAllAsksFirst(in window: NSWindow, model: GestureModel) async throws {
        let trackpadBindings = model.settings.trackpadBindings
        let characterBindings = model.settings.characterBindings
        let clearTitle = String(localized: "모두 지우기…")
        let question = String(localized: "트랙패드 제스처에 지정한 동작을 모두 지울까요?")
        let message = String(localized: "모든 앱과 앱별 항목에 지정한 동작이 모두 지워집니다. 남겨 두려면 먼저 프리셋을 내보내세요.")

        try await press(buttonLabeled: clearTitle, in: window)
        let cancelled = try await expectAlert(in: window, titled: question, message: message)
        try await click(Self.button(in: cancelled) { $0.keyEquivalent == Self.cancelKeyEquivalent }, closing: window)
        XCTAssertEqual(model.settings.trackpadBindings, trackpadBindings)

        try await press(buttonLabeled: clearTitle, in: window)
        let confirmed = try await expectAlert(in: window, titled: question, message: message)
        let clearAll = String(localized: "모두 지우기")
        try await click(Self.button(in: confirmed) { $0.title == clearAll }, closing: window)
        XCTAssertTrue(model.settings.trackpadBindings.isEmpty)
        XCTAssertEqual(model.settings.characterBindings, characterBindings)
    }

    private func prepareProcessForPanels(startingIn directory: URL) -> () -> Void {
        let defaults = UserDefaults.standard
        let domainName = Bundle.main.bundleIdentifier ?? ""
        let savedPanelState = Self.panelState(in: defaults, domainName: domainName)
        let savedEnhancedUserInterface = NSApp.value(forKey: Self.enhancedUserInterfaceKey) as? Bool ?? false
        defaults.set(directory.path, forKey: Self.panelStartDirectoryKey)
        NSApp.setValue(true, forKey: Self.enhancedUserInterfaceKey)
        return {
            NSApp.setValue(savedEnhancedUserInterface, forKey: Self.enhancedUserInterfaceKey)
            for key in Self.panelState(in: defaults, domainName: domainName).keys where savedPanelState[key] == nil {
                defaults.removeObject(forKey: key)
            }
            for (key, value) in savedPanelState {
                defaults.set(value, forKey: key)
            }
        }
    }

    private func press(buttonLabeled label: String, in window: NSWindow) async throws {
        Self.press(try await element(role: Self.buttonRole, label: label, in: window))
    }

    private func choose(_ menuItemTitle: String, fromMenuOf element: NSObject) async throws {
        pendingMenuItemTitle = menuItemTitle
        Self.press(element)
        let isChosen = await waitUntil { pendingMenuItemTitle == nil }
        pendingMenuItemTitle = nil
        XCTAssertTrue(isChosen, "No menu with the item \(menuItemTitle) opened.")
        let isClosed = await waitUntil { trackingMenus.isEmpty }
        XCTAssertTrue(isClosed, "The menu with \(menuItemTitle) stayed open.")
    }

    @objc private func menuDidBeginTracking(_ notification: Notification) {
        guard let menu = notification.object as? NSMenu else {
            return
        }
        trackingMenus.append(menu)
        if let title = pendingMenuItemTitle, let index = menu.items.firstIndex(where: { $0.title == title }) {
            pendingMenuItemTitle = nil
            menu.performActionForItem(at: index)
        }
        Task {
            menu.cancelTracking()
        }
    }

    @objc private func menuDidEndTracking(_ notification: Notification) {
        trackingMenus.removeAll { $0 === notification.object as? NSMenu }
    }

    private func expectFilePanel(in window: NSWindow, allowing contentTypes: [UTType], named name: String? = nil) async throws {
        let sheet = try await attachedSheet(of: window)
        let panel = try XCTUnwrap(sheet as? NSSavePanel, "Expected a file panel, got \(type(of: sheet)).")
        XCTAssertEqual(panel.allowedContentTypes, contentTypes)
        if let name {
            XCTAssertEqual(panel.nameFieldStringValue, name)
        }
        panel.cancel(nil)
        let isClosed = await waitUntil { window.attachedSheet == nil }
        XCTAssertTrue(isClosed, "The file panel stayed on the settings window after cancelling.")
    }

    private func expectAlert(in window: NSWindow, titled title: String, message: String) async throws -> NSWindow {
        let alert = try await attachedSheet(of: window)
        XCTAssertFalse(alert is NSSavePanel, "Expected an alert, got a file panel.")
        let texts = Self.views(of: NSTextField.self, in: alert).map(\.stringValue)
        XCTAssertTrue(texts.contains(title), "Alert texts: \(texts)")
        XCTAssertTrue(texts.contains(message), "Alert texts: \(texts)")
        return alert
    }

    private func click(_ button: NSButton, closing window: NSWindow) async {
        button.performClick(nil)
        let isClosed = await waitUntil { window.attachedSheet == nil }
        XCTAssertTrue(isClosed, "The alert stayed on the settings window after \(button.title).")
    }

    private func attachedSheet(of window: NSWindow) async throws -> NSWindow {
        _ = await waitUntil { window.attachedSheet != nil }
        let sheet = try XCTUnwrap(window.attachedSheet, "Nothing appeared on the settings window.")
        sheet.alphaValue = 0
        return sheet
    }

    private func element(role: String, label: String?, in window: NSWindow) async throws -> NSObject {
        var found: NSObject?
        _ = await waitUntil {
            found = window.contentView.flatMap { Self.accessibilityElement(role: role, label: label, under: $0, depth: 0) }
            return found != nil
        }
        let labels = window.contentView.map { Self.labels(under: $0, depth: 0) } ?? []
        return try XCTUnwrap(found, "No \(role) labeled \(label ?? "-") among \(labels.joined(separator: " | ")).")
    }

    private func waitUntil(_ condition: () -> Bool) async -> Bool {
        let deadline = ProcessInfo.processInfo.systemUptime + Self.timeout
        while !condition() {
            guard ProcessInfo.processInfo.systemUptime < deadline else {
                return false
            }
            try? await Task.sleep(for: Self.pollInterval)
        }
        return true
    }

    private func makeTemporaryDirectory() throws -> URL {
        let directory = URL.temporaryDirectory.appending(path: "BindingPanelTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        return directory
    }

    private static func panelState(in defaults: UserDefaults, domainName: String) -> [String: Any] {
        (defaults.persistentDomain(forName: domainName) ?? [:]).filter { key, _ in
            panelStateKeyPrefixes.contains { key.hasPrefix($0) }
        }
    }

    private static func accessibilityElement(role: String, label: String?, under element: NSObject, depth: Int) -> NSObject? {
        if accessibilityString("accessibilityRole", of: element) == role,
           label == nil || names(of: element).contains(label) {
            return element
        }
        guard depth < maximumAccessibilityDepth, element.responds(to: NSSelectorFromString("accessibilityChildren")) else {
            return nil
        }
        let children = (element.value(forKey: "accessibilityChildren") as? [Any] ?? []).compactMap { $0 as? NSObject }
        for child in children {
            if let found = accessibilityElement(role: role, label: label, under: child, depth: depth + 1) {
                return found
            }
        }
        return nil
    }

    private static func labels(under element: NSObject, depth: Int) -> [String] {
        let label = names(of: element).compactMap(\.self).joined(separator: " / ")
        let own = label.isEmpty ? [] : ["\(accessibilityString("accessibilityRole", of: element) ?? "-"): \(label)"]
        guard depth < maximumAccessibilityDepth, element.responds(to: NSSelectorFromString("accessibilityChildren")) else {
            return own
        }
        let children = (element.value(forKey: "accessibilityChildren") as? [Any] ?? []).compactMap { $0 as? NSObject }
        return own + children.flatMap { labels(under: $0, depth: depth + 1) }
    }

    private static func names(of element: NSObject) -> [String?] {
        ["accessibilityLabel", "accessibilityTitle"].map { accessibilityString($0, of: element) }
    }

    private static func accessibilityString(_ key: String, of element: NSObject) -> String? {
        guard element.responds(to: NSSelectorFromString(key)) else {
            return nil
        }
        let value = element.value(forKey: key)
        return value as? String ?? (value as? NSAttributedString)?.string
    }

    private static func press(_ element: NSObject) {
        _ = (element as AnyObject).accessibilityPerformPress?()
    }

    private static func button(in window: NSWindow, matching isWanted: (NSButton) -> Bool) throws -> NSButton {
        let buttons = views(of: NSButton.self, in: window)
        return try XCTUnwrap(buttons.first(where: isWanted), "No such button among \(buttons.map(\.title)).")
    }

    private static func views<Element: NSView>(of type: Element.Type, in window: NSWindow) -> [Element] {
        guard let contentView = window.contentView else {
            return []
        }
        return descendants(of: contentView).compactMap { $0 as? Element }
    }

    private static func descendants(of view: NSView) -> [NSView] {
        view.subviews + view.subviews.flatMap(descendants)
    }
}
