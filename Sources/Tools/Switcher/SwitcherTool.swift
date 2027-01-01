import Foundation
import Observation
import SwitcherKit
import SwiftUI

@MainActor
@Observable
final class SwitcherTool {
    let store: PreferenceStore
    @ObservationIgnored private lazy var controller = SwitcherController(store: store)
    private(set) var isRunning = false

    init(store: PreferenceStore = PreferenceStore()) {
        self.store = store
    }

    @ObservationIgnored var isSuspended = false {
        didSet {
            if isRunning, isSuspended != oldValue {
                controller.setSuspended(isSuspended)
            }
        }
    }

    func start() {
        guard !isRunning else {
            return
        }
        isRunning = true
        controller.start()
        controller.setSuspended(isSuspended)
    }

    func stop() {
        guard isRunning else {
            return
        }
        isRunning = false
        controller.stop()
    }

    func setRecording(_ isRecording: Bool) {
        if isRunning {
            controller.isRecordingShortcut = isRecording
        }
    }

    func setDisablesNativeCommandTab(_ isDisabled: Bool) {
        store.update { $0.advanced.disableNativeCmdTab = isDisabled }
        if isRunning {
            controller.applyNativeCommandTab()
        }
    }

    func restartEventTap() {
        if isRunning {
            controller.restartEventTap()
        }
    }
}

extension PreferenceStore {
    func binding<Value>(_ keyPath: WritableKeyPath<SettingsSchema, Value>) -> Binding<Value> {
        Binding {
            self.settings[keyPath: keyPath]
        } set: { value in
            self.update { $0[keyPath: keyPath] = value }
        }
    }
}
