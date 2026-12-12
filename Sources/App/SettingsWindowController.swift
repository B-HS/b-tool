import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private let model: AppModel
    private var window: NSWindow?
    private var selectedTabIndex = 0

    init(model: AppModel) {
        self.model = model
    }

    func show() {
        let window = loadWindow()
        if !window.isVisible {
            window.center()
        }
        NSApplication.shared.activate()
        window.makeKeyAndOrderFront(nil)
    }

    func loadWindow() -> NSWindow {
        if let window {
            return window
        }
        let window = makeWindow()
        self.window = window
        return window
    }

    func select(_ tab: SettingsTab) {
        selectedTabIndex = SettingsTab.allCases.firstIndex(of: tab) ?? 0
        tabViewController?.selectedTabViewItemIndex = selectedTabIndex
    }

    func windowWillClose(_ notification: Notification) {
        selectedTabIndex = tabViewController?.selectedTabViewItemIndex ?? selectedTabIndex
        Task { @MainActor [weak self] in
            guard let self, self.window?.isVisible != true else {
                return
            }
            self.window = nil
        }
    }

    private var tabViewController: NSTabViewController? {
        window?.contentViewController as? NSTabViewController
    }

    private func makeWindow() -> NSWindow {
        let tabViewController = NSTabViewController()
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
        tabViewController.selectedTabViewItemIndex = selectedTabIndex
        let window = NSWindow(contentViewController: tabViewController)
        window.styleMask = [.titled, .closable]
        window.toolbarStyle = .preference
        window.isReleasedWhenClosed = false
        window.delegate = self
        return window
    }
}
