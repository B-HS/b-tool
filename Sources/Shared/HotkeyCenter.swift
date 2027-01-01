import Carbon.HIToolbox
import Foundation
import Observation

@MainActor
@Observable
final class HotkeyCenter {
    private struct Assignment {
        let id: String
        let name: String
        let shortcut: Shortcut
        let isAlwaysOn: Bool
        let onPress: () -> Void
        let onRelease: () -> Void
    }

    private(set) var failures: [String: String] = [:]
    private(set) var isRecording = false

    @ObservationIgnored var onRecordingChange: ((Bool) -> Void)?
    @ObservationIgnored var isPaused = false {
        didSet {
            if isPaused != oldValue {
                synchronize()
            }
        }
    }

    @ObservationIgnored private let registrar: any HotkeyRegistering
    @ObservationIgnored private var assignments: [Assignment] = []
    @ObservationIgnored private var slots: [UInt32: Assignment] = [:]
    @ObservationIgnored private var nextSlot: UInt32 = 1
    @ObservationIgnored private var isUpdating = false

    init(registrar: any HotkeyRegistering = CarbonHotkeyRegistrar()) {
        self.registrar = registrar
        registrar.onEvent = { [weak self] slot, phase in
            self?.handle(slot: slot, phase: phase)
        }
    }

    func assign(
        _ shortcut: Shortcut?,
        to id: String,
        name: String,
        isAlwaysOn: Bool = false,
        onPress: @escaping () -> Void,
        onRelease: @escaping () -> Void = {}
    ) {
        let assignment = shortcut.flatMap { shortcut in
            shortcut.isValid ? Assignment(
                id: id,
                name: name,
                shortcut: shortcut,
                isAlwaysOn: isAlwaysOn,
                onPress: onPress,
                onRelease: onRelease
            ) : nil
        }
        if let index = assignments.firstIndex(where: { $0.id == id }) {
            if let assignment {
                assignments[index] = assignment
            } else {
                assignments.remove(at: index)
            }
        } else if let assignment {
            assignments.append(assignment)
        }
        synchronize()
    }

    func remove(prefix: String) {
        update {
            assignments.removeAll { $0.id.hasPrefix(prefix) }
        }
    }

    func update(_ changes: () -> Void) {
        isUpdating = true
        changes()
        isUpdating = false
        synchronize()
    }

    func setRecording(_ isRecording: Bool) {
        guard self.isRecording != isRecording else {
            return
        }
        self.isRecording = isRecording
        synchronize()
        onRecordingChange?(isRecording)
    }

    private func synchronize() {
        guard !isUpdating else {
            return
        }
        for slot in slots.keys {
            registrar.unregister(slot: slot)
        }
        slots.removeAll()
        var failures: [String: String] = [:]
        var owners: [Shortcut: String] = [:]
        for assignment in assignments where !isPaused || assignment.isAlwaysOn {
            if let owner = owners[assignment.shortcut] {
                failures[assignment.id] = String(localized: "‘\(owner)’에서 이미 쓰는 단축키입니다.")
                continue
            }
            owners[assignment.shortcut] = assignment.name
            guard !isRecording else {
                continue
            }
            let slot = nextSlot
            nextSlot &+= 1
            let status = registrar.register(assignment.shortcut, slot: slot)
            guard status == noErr else {
                failures[assignment.id] = status == OSStatus(eventHotKeyExistsErr)
                    ? String(localized: "다른 앱이 쓰는 단축키입니다.")
                    : String(localized: "단축키를 등록하지 못했습니다. (\(Int(status)))")
                continue
            }
            slots[slot] = assignment
        }
        if self.failures != failures {
            self.failures = failures
        }
    }

    private func handle(slot: UInt32, phase: HotkeyPhase) {
        guard let assignment = slots[slot] else {
            return
        }
        switch phase {
        case .pressed: assignment.onPress()
        case .released: assignment.onRelease()
        }
    }
}
