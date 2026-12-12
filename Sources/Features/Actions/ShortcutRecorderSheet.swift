import AppKit
import GestureCore
import SwiftUI

struct ShortcutRecorderSheet: View {
    private static let escapeKeyCode: UInt16 = 53
    private static let sheetWidth: CGFloat = 380
    private static let displayHeight: CGFloat = 52

    let onSave: @MainActor (GestureCore.KeyboardShortcut) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var shortcut: GestureCore.KeyboardShortcut?
    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("키보드 단축키")
                .font(.headline)
            Text("제스처가 보낼 키 조합을 누르세요. Esc 를 누르면 녹화를 멈춥니다.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: recordedText)
                .font(.title2.monospaced())
                .foregroundStyle(shortcut == nil ? .secondary : .primary)
                .frame(maxWidth: .infinity, minHeight: Self.displayHeight)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
            HStack {
                Button("다시 녹화") {
                    startRecording()
                }
                .disabled(isRecording)
                Spacer()
                Button("취소", role: .cancel) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
                Button("저장") {
                    if let shortcut {
                        onSave(shortcut)
                    }
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(shortcut == nil)
            }
        }
        .padding(20)
        .frame(width: Self.sheetWidth)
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
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
    }
}
