import AppKit
import SwiftUI

@MainActor
final class RotationConfirmationWindow {
    private let tool: DisplayTool
    private var panel: NSPanel?

    init(tool: DisplayTool) {
        self.tool = tool
    }

    func update() {
        guard tool.confirmation != nil else {
            panel?.orderOut(nil)
            panel = nil
            return
        }
        guard panel == nil else {
            return
        }
        let controller = NSHostingController(rootView: RotationConfirmationView(tool: tool))
        let panel = NSPanel(contentViewController: controller)
        panel.styleMask = [.titled, .fullSizeContentView]
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isReleasedWhenClosed = false
        panel.level = .modalPanel
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.center()
        self.panel = panel
        NSApplication.shared.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }
}

struct RotationConfirmationView: View {
    private static let width: CGFloat = 380

    let tool: DisplayTool

    var body: some View {
        DialogFrame("이 방향을 유지할까요?", width: Self.width) {
            if let confirmation = tool.confirmation {
                VStack(alignment: .leading, spacing: 6) {
                    Text("\(confirmation.displayName) · \(confirmation.angle.rawValue)°")
                        .text(.label, .medium)
                        .foregroundStyle(.ink)
                    Text("\(confirmation.remainingSeconds)초 안에 고르지 않으면 이전 방향으로 돌아갑니다.")
                        .text(.note)
                        .foregroundStyle(.mutedInk)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
        } footer: {
            Spacer(minLength: 0)
            Button("되돌리기") { tool.resolve(keeping: false) }
                .buttonStyle(.box(size: .md))
                .keyboardShortcut(.cancelAction)
            Button("유지") { tool.resolve(keeping: true) }
                .buttonStyle(.box(.strong, size: .md))
                .keyboardShortcut(.defaultAction)
        }
        .ignoresSafeArea()
    }
}
