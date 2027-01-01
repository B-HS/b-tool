import AppKit
import Observation
import SwiftUI

@MainActor
final class StatusItemController: NSObject {
    private struct Face: Equatable {
        let isVisible: Bool
        let symbol: String?
        let text: String?
        let needsAttention: Bool
    }

    private let hub: ToolHub
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private var faceTask: Task<Void, Never>?

    init(hub: ToolHub) {
        self.hub = hub
        super.init()
        popover.behavior = .transient
        popover.animates = false
        let controller = NSHostingController(rootView: PanelView(closePanel: { [weak self] in self?.closePanel() }).hubEnvironment(hub))
        controller.sizingOptions = .preferredContentSize
        popover.contentViewController = controller
        item.button?.target = self
        item.button?.action = #selector(click)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseUp])
        item.button?.imagePosition = .imageLeading
        item.button?.setAccessibilityLabel("b-tool")
        observeFace()
    }

    func closePanel() {
        popover.performClose(nil)
    }

    @objc private func click() {
        if NSApplication.shared.currentEvent?.type == .rightMouseUp {
            showMenu()
        } else if popover.isShown {
            closePanel()
        } else if let button = item.button {
            NSApplication.shared.activate()
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            let window = popover.contentViewController?.view.window
            window?.makeKey()
            window?.makeFirstResponder(nil)
        }
    }

    private func showMenu() {
        let menu = NSMenu()
        menu.addItem(withTitle: String(localized: "설정…"), action: #selector(openSettings), keyEquivalent: ",").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: String(localized: "b-tool 종료"), action: #selector(quit), keyEquivalent: "q").target = self
        item.menu = menu
        item.button?.performClick(nil)
        item.menu = nil
    }

    @objc private func openSettings() {
        hub.openSettings(hub.route)
    }

    @objc private func quit() {
        NSApplication.shared.terminate(nil)
    }

    private func observeFace() {
        faceTask = Task { [weak self] in
            let faces = Observations<Face, Never>.untilFinished { [weak self] in
                guard let self else {
                    return .finish
                }
                return .next(self.face)
            }
            var shown: Face?
            for await face in faces where face != shown {
                shown = face
                self?.show(face)
            }
        }
    }

    private var face: Face {
        let isSoundOn = hub.isEnabled(.sound)
        let style = isSoundOn ? hub.preferences.menuBarFace : .app
        let audio = hub.sound.audio
        return Face(
            isVisible: hub.preferences.showsMenuBarIcon,
            symbol: style == .app ? nil : audio.menuBarSymbol,
            text: style == .volumePercent
                ? VolumeFormatter.percent(audio.volume, decimals: hub.sound.store.settings.decimals) + "%"
                : nil,
            needsAttention: hub.needsAccessibility
        )
    }

    private func show(_ face: Face) {
        item.isVisible = face.isVisible
        let image = face.symbol.flatMap { NSImage(systemSymbolName: $0, accessibilityDescription: nil) }
            ?? BrandMark.menuBarImage(needsAttention: face.needsAttention)
        image.isTemplate = true
        item.button?.image = image
        item.button?.title = face.text.map { " \($0)" } ?? ""
        item.button?.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
    }
}
