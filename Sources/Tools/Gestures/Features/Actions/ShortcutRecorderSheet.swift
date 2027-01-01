import AppKit
import GestureCore
import SwiftUI

struct ShortcutRecorderSheet: View {
    private static let escapeKeyCode: UInt16 = 53
    private static let sheetWidth: CGFloat = 380
    private static let displayHeight: CGFloat = 52

    let onSave: @MainActor (GestureCore.KeyboardShortcut) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(HotkeyCenter.self) private var hotkeys
    @State private var shortcut: GestureCore.KeyboardShortcut?
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        DialogFrame("키보드 단축키", width: Self.sheetWidth) {
            VStack(alignment: .leading, spacing: 12) {
                Text("제스처가 보낼 키 조합을 누르세요. Esc 를 누르면 기록을 멈춥니다.")
                    .text(.label)
                    .foregroundStyle(.mutedInk)
                    .paragraph()
                Text(verbatim: recordedText)
                    .text(.title, .medium, shortcut == nil ? .sans : .mono)
                    .foregroundStyle(shortcut == nil ? Tone.mutedInk : .ink)
                    .frame(maxWidth: .infinity, minHeight: Self.displayHeight)
                    .overlay {
                        RoundedRectangle(cornerRadius: Metric.radius).strokeBorder(isRecording ? Tone.signal : .border)
                    }
            }
            .padding(16)
        } footer: {
            Button("다시 기록") { startRecording() }
                .buttonStyle(.box(.ghost, size: .md))
                .disabled(isRecording)
            Spacer(minLength: 0)
            Button("취소") { dismiss() }
                .buttonStyle(.box(size: .md))
                .keyboardShortcut(.cancelAction)
            Button("저장") {
                if let shortcut {
                    onSave(shortcut)
                }
                dismiss()
            }
            .buttonStyle(.box(.strong, size: .md))
            .keyboardShortcut(.defaultAction)
            .disabled(shortcut == nil)
        }
        .onAppear {
            startRecording()
        }
        .onDisappear {
            stopRecording()
        }
    }

    private var recordedText: String {
        if isRecording {
            return String(localized: "키를 누르세요…")
        }
        return shortcut?.displayString ?? String(localized: "기록한 키 없음")
    }

    private func startRecording() {
        guard monitor == nil else {
            return
        }
        isRecording = true
        hotkeys.setRecording(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode != Self.escapeKeyCode {
                shortcut = GestureCore.KeyboardShortcut(
                    recordedKeyCode: event.keyCode,
                    characters: ASCIIKeyboardLayout.characters(forKeyCode: event.keyCode)
                        ?? event.characters(byApplyingModifiers: []),
                    modifierFlags: event.modifierFlags
                )
            }
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        isRecording = false
        hotkeys.setRecording(false)
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }
}
