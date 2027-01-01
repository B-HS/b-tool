import AppKit
import AVFoundation
import CoreGraphics
import Observation

@MainActor
@Observable
final class PrivacyAccess {
    private enum Pane: String {
        case screenRecording = "Privacy_ScreenCapture"
        case microphone = "Privacy_Microphone"
        case inputMonitoring = "Privacy_ListenEvent"
    }

    private(set) var hasScreenRecording = CGPreflightScreenCaptureAccess()
    private(set) var microphoneStatus = AVCaptureDevice.authorizationStatus(for: .audio)

    func refresh() {
        hasScreenRecording = CGPreflightScreenCaptureAccess()
        microphoneStatus = AVCaptureDevice.authorizationStatus(for: .audio)
    }

    func requestScreenRecording() {
        if !CGRequestScreenCaptureAccess() {
            open(.screenRecording)
        }
        refresh()
    }

    func requestMicrophone() {
        guard microphoneStatus == .notDetermined else {
            open(.microphone)
            return
        }
        Task {
            _ = await AVCaptureDevice.requestAccess(for: .audio)
            refresh()
        }
    }

    func openInputMonitoring() {
        open(.inputMonitoring)
    }

    private func open(_ pane: Pane) {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane.rawValue)") else {
            return
        }
        NSWorkspace.shared.open(url)
    }
}
