import AppKit
import LockKit
import Observation
import SwiftUI

@MainActor
@Observable
final class LockPromptModel {
    var attempt = ""
    var isBiometricAvailable = false
    var showsEmergencyHint = false
    private(set) var error: LockSurfaceError?
    private(set) var failureCount = 0
    @ObservationIgnored var onSubmit: (String) -> Void = { _ in }
    @ObservationIgnored var onBiometric: () -> Void = {}

    func reset() {
        attempt = ""
        error = nil
        failureCount = 0
        showsEmergencyHint = false
    }

    func show(_ error: LockSurfaceError) {
        self.error = error
        failureCount += 1
        NSSound.beep()
    }

    func submit() {
        guard !attempt.isEmpty else {
            return
        }
        let password = attempt
        attempt = ""
        onSubmit(password)
    }
}

struct LockPromptView: View {
    private static let fieldWidth: CGFloat = 280
    private static let biometricDelay = Duration.milliseconds(300)
    private static let clockSize: CGFloat = 72

    @Bindable var model: LockPromptModel
    @State private var isCapsLockOn = NSEvent.modifierFlags.contains(.capsLock)
    @State private var monitor: Any?
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(spacing: 32) {
            TimelineView(.everyMinute) { timeline in
                VStack(spacing: 4) {
                    Text(timeline.date, format: .dateTime.hour().minute())
                        .font(TextFace.sans.font(Self.clockSize, .medium))
                        .monospacedDigit()
                        .foregroundStyle(.ink)
                    Text(timeline.date, format: .dateTime.month(.wide).day().weekday(.wide))
                        .text(.lead)
                        .foregroundStyle(.mutedInk)
                }
            }
            VStack(spacing: 12) {
                field
                message.frame(height: 16)
                if model.isBiometricAvailable {
                    Button(action: model.onBiometric) {
                        Label("Touch ID 사용", systemImage: "touchid")
                    }
                    .buttonStyle(.box(.ghost))
                }
                if model.showsEmergencyHint {
                    Text("비상 해제: \(HotkeyCombo.emergencyUnlock.displayString)")
                        .text(.note)
                        .foregroundStyle(.mutedInk)
                }
            }
            .frame(width: Self.fieldWidth)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .environment(\.colorScheme, .dark)
        .task {
            isFocused = true
            if model.isBiometricAvailable, model.failureCount == 0 {
                try? await Task.sleep(for: Self.biometricDelay)
                model.onBiometric()
            }
        }
        .onAppear {
            monitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { event in
                isCapsLockOn = event.modifierFlags.contains(.capsLock)
                return event
            }
        }
        .onDisappear {
            if let monitor {
                NSEvent.removeMonitor(monitor)
            }
            monitor = nil
        }
    }

    private var field: some View {
        HStack(spacing: Metric.gap) {
            Image(systemName: "lock.fill").font(.system(size: 12)).foregroundStyle(.mutedInk)
            SecureField(text: $model.attempt, prompt: Text("암호").foregroundStyle(.mutedInk)) { Text("암호") }
                .textFieldStyle(.plain)
                .text(.lead)
                .foregroundStyle(.ink)
                .focused($isFocused)
                .onSubmit(model.submit)
            if isCapsLockOn {
                Image(systemName: "capslock.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(.warning)
                    .accessibilityLabel(Text("Caps Lock 켜짐"))
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 36)
        .overlay {
            RoundedRectangle(cornerRadius: Metric.radius)
                .strokeBorder(model.error == nil ? Tone.field : .destructive)
        }
        .modifier(Shake(count: model.failureCount))
    }

    @ViewBuilder
    private var message: some View {
        switch model.error {
        case .wrongPassword:
            Text("암호가 맞지 않습니다.").text(.note).foregroundStyle(.destructive)
        case .biometricFailed:
            Text("Touch ID 로 확인하지 못했습니다.").text(.note).foregroundStyle(.destructive)
        case nil:
            if isCapsLockOn {
                Text("Caps Lock 이 켜져 있습니다.").text(.note).foregroundStyle(.mutedInk)
            }
        }
    }
}

private struct Shake: ViewModifier {
    private static let distance: CGFloat = 6

    let count: Int
    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    func body(content: Content) -> some View {
        let strength: CGFloat = reducesMotion ? 0 : 1
        content.keyframeAnimator(initialValue: CGFloat.zero, trigger: count) { view, offset in
            view.offset(x: offset * strength)
        } keyframes: { _ in
            LinearKeyframe(Self.distance, duration: 0.05)
            LinearKeyframe(-Self.distance, duration: 0.07)
            LinearKeyframe(Self.distance / 2, duration: 0.06)
            LinearKeyframe(0, duration: 0.05)
        }
    }
}
