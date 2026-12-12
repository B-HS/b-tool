import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController {
    private let model: AppModel
    private let tabViewController = NSTabViewController()
    private(set) lazy var window = makeWindow()

    init(model: AppModel) {
        self.model = model
    }

    func show() {
        if !window.isVisible {
            window.center()
        }
        NSApplication.shared.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func select(_ tab: SettingsTab) {
        tabViewController.selectedTabViewItemIndex = SettingsTab.allCases.firstIndex(of: tab) ?? 0
    }

    private func makeWindow() -> NSWindow {
        tabViewController.tabStyle = .toolbar
        for tab in SettingsTab.allCases {
            let hostingController = NSHostingController(rootView: SettingsTabView(tab: tab).environment(model))
            hostingController.sizingOptions = .preferredContentSize
            hostingController.title = tab.localizedTitle
            let item = NSTabViewItem(viewController: hostingController)
            item.label = tab.localizedTitle
            item.image = NSImage(systemSymbolName: tab.symbolName, accessibilityDescription: tab.localizedTitle)
            tabViewController.addTabViewItem(item)
        }
        let window = NSWindow(contentViewController: tabViewController)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        return window
    }
}
