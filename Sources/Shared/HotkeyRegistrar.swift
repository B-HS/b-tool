import Carbon.HIToolbox
import Foundation

enum HotkeyPhase {
    case pressed
    case released
}

@MainActor
protocol HotkeyRegistering: AnyObject {
    var onEvent: ((UInt32, HotkeyPhase) -> Void)? { get set }
    func register(_ shortcut: Shortcut, slot: UInt32) -> OSStatus
    func unregister(slot: UInt32)
}

private let hotkeySignature: OSType = 0x42544F4C

@MainActor
final class CarbonHotkeyRegistrar: HotkeyRegistering {
    var onEvent: ((UInt32, HotkeyPhase) -> Void)?
    private var handler: EventHandlerRef?
    private var references: [UInt32: EventHotKeyRef] = [:]

    func register(_ shortcut: Shortcut, slot: UInt32) -> OSStatus {
        installHandlerIfNeeded()
        var reference: EventHotKeyRef?
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.modifiers,
            EventHotKeyID(signature: hotkeySignature, id: slot),
            GetApplicationEventTarget(),
            0,
            &reference
        )
        references[slot] = reference
        return status
    }

    func unregister(slot: UInt32) {
        if let reference = references.removeValue(forKey: slot) {
            UnregisterEventHotKey(reference)
        }
    }

    private func installHandlerIfNeeded() {
        guard handler == nil else {
            return
        }
        let types = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        InstallEventHandler(
            GetApplicationEventTarget(),
            handleHotkeyEvent,
            types.count,
            types,
            Unmanaged.passUnretained(self).toOpaque(),
            &handler
        )
    }

    fileprivate func receive(slot: UInt32, phase: HotkeyPhase) {
        onEvent?(slot, phase)
    }
}

private func handleHotkeyEvent(
    _ next: EventHandlerCallRef?,
    _ event: EventRef?,
    _ context: UnsafeMutableRawPointer?
) -> OSStatus {
    guard let event, let context else {
        return OSStatus(eventNotHandledErr)
    }
    var identifier = EventHotKeyID()
    let status = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &identifier
    )
    guard status == noErr, identifier.signature == hotkeySignature else {
        return OSStatus(eventNotHandledErr)
    }
    let phase: HotkeyPhase = GetEventKind(event) == UInt32(kEventHotKeyReleased) ? .released : .pressed
    let registrar = Unmanaged<CarbonHotkeyRegistrar>.fromOpaque(context).takeUnretainedValue()
    let slot = identifier.id
    MainActor.assumeIsolated {
        registrar.receive(slot: slot, phase: phase)
    }
    return noErr
}
