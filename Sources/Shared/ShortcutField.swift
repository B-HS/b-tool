import AppKit
import SwiftUI

struct ShortcutField: View {
    private static let escapeKeyCode: UInt16 = 53
    private static let minimumWidth: CGFloat = 92

    let label: LocalizedStringResource
    let text: String?
    var failure: String?
    var requiresModifier = false
    var onClear: (() -> Void)?
    let onRecord: (Shortcut) -> Void

    @Environment(HotkeyCenter.self) private var hotkeys
    @State private var monitor: Any?
    @State private var isRecording = false

    var body: some View {
        HStack(spacing: 4) {
            if let failure {
                Image(systemName: "exclamationmark.triangle")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.warning)
                    .help(Text(verbatim: failure))
                    .accessibilityLabel(Text(verbatim: failure))
            }
            Button(action: toggle) {
                Group {
                    if isRecording {
                        Text("키를 누르세요…").foregroundStyle(.signal)
                    } else if let text {
                        Text(verbatim: text).font(.system(size: TextSize.label.rawValue, weight: .medium))
                    } else {
                        Text("없음").foregroundStyle(.mutedInk)
                    }
                }
                .frame(minWidth: Self.minimumWidth)
            }
            .buttonStyle(.box())
            .accessibilityLabel(Text(label))
            .accessibilityValue(Text(verbatim: text ?? ""))
            .help(Text("누르고 새 단축키를 입력하세요. Esc 를 누르면 취소합니다."))
            if let onClear {
                let canClear = text != nil && !isRecording
                IconButton("단축키 지우기", symbol: "xmark", action: onClear)
                    .opacity(canClear ? 1 : 0)
                    .disabled(!canClear)
                    .accessibilityHidden(!canClear)
            }
        }
        .onDisappear(perform: stop)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { _ in
            stop()
        }
    }

    private func toggle() {
        if isRecording {
            stop()
        } else {
            start()
        }
    }

    private func start() {
        guard monitor == nil, !hotkeys.isRecording else {
            return
        }
        isRecording = true
        hotkeys.setRecording(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            record(event)
            return nil
        }
    }

    private func record(_ event: NSEvent) {
        let shortcut = Shortcut(keyCode: UInt32(event.keyCode), flags: event.modifierFlags)
        if event.keyCode == Self.escapeKeyCode, shortcut.modifiers == 0 {
            stop()
            return
        }
        guard shortcut.isValid, !requiresModifier || shortcut.modifiers != 0 else {
            NSSound.beep()
            return
        }
        stop()
        onRecord(shortcut)
    }

    private func stop() {
        guard let monitor else {
            return
        }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
        isRecording = false
        hotkeys.setRecording(false)
    }
}
