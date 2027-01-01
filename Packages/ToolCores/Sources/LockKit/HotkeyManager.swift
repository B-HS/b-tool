import Foundation
import Carbon.HIToolbox

public protocol HotkeyManaging: AnyObject {
    func register(_ combo: HotkeyCombo, id: String, action: @escaping () -> Void) throws
    func unregister(id: String)
    func unregisterAll()
    func isRegistered(id: String) -> Bool
}

public enum HotkeyError: Error, Equatable {
    case alreadyRegistered(id: String)
    case registrationFailed(OSStatus)
    case noModifier
}

public final class CarbonHotkeyManager: HotkeyManaging {
    private struct Registration {
        let ref: EventHotKeyRef
        let action: () -> Void
        let hotKeyID: UInt32
    }

    private static let signature: OSType = 0x53435253
    private static var sharedActions: [UInt32: () -> Void] = [:]
    private static var handlerInstalled = false
    private static let sharedLock = NSLock()

    private var registrations: [String: Registration] = [:]
    private var nextHotKeyID: UInt32 = 1
    private let lock = NSLock()

    public init() {
        Self.installHandlerIfNeeded()
    }

    deinit {
        unregisterAll()
    }

    public func register(_ combo: HotkeyCombo, id: String, action: @escaping () -> Void) throws {
        guard combo.hasAnyModifier else { throw HotkeyError.noModifier }
        lock.lock(); defer { lock.unlock() }
        guard registrations[id] == nil else { throw HotkeyError.alreadyRegistered(id: id) }

        let hkid = nextHotKeyID
        nextHotKeyID += 1
        let eventHotKeyID = EventHotKeyID(signature: Self.signature, id: hkid)
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            combo.keyCode,
            combo.modifiers,
            eventHotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        guard status == noErr, let ref else {
            throw HotkeyError.registrationFailed(status)
        }
        Self.sharedLock.lock()
        Self.sharedActions[hkid] = action
        Self.sharedLock.unlock()
        registrations[id] = Registration(ref: ref, action: action, hotKeyID: hkid)
    }

    public func unregister(id: String) {
        lock.lock(); defer { lock.unlock() }
        guard let reg = registrations.removeValue(forKey: id) else { return }
        UnregisterEventHotKey(reg.ref)
        Self.sharedLock.lock()
        Self.sharedActions.removeValue(forKey: reg.hotKeyID)
        Self.sharedLock.unlock()
    }

    public func unregisterAll() {
        lock.lock(); defer { lock.unlock() }
        for (_, reg) in registrations {
            UnregisterEventHotKey(reg.ref)
            Self.sharedLock.lock()
            Self.sharedActions.removeValue(forKey: reg.hotKeyID)
            Self.sharedLock.unlock()
        }
        registrations.removeAll()
    }

    public func isRegistered(id: String) -> Bool {
        lock.lock(); defer { lock.unlock() }
        return registrations[id] != nil
    }

    private static func installHandlerIfNeeded() {
        sharedLock.lock(); defer { sharedLock.unlock() }
        guard !handlerInstalled else { return }
        handlerInstalled = true
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, eventRef, _ -> OSStatus in
                var hkid = EventHotKeyID()
                let status = GetEventParameter(
                    eventRef,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hkid
                )
                guard status == noErr else { return noErr }
                CarbonHotkeyManager.sharedLock.lock()
                let action = CarbonHotkeyManager.sharedActions[hkid.id]
                CarbonHotkeyManager.sharedLock.unlock()
                if let action {
                    DispatchQueue.main.async(execute: action)
                }
                return noErr
            },
            1,
            &eventType,
            nil,
            nil
        )
    }
}

public final class MockHotkeyManager: HotkeyManaging {
    public private(set) var registered: [String: (HotkeyCombo, () -> Void)] = [:]
    public var registerCount = 0
    public var unregisterCount = 0
    public var shouldFail = false

    public init() {}

    public func register(_ combo: HotkeyCombo, id: String, action: @escaping () -> Void) throws {
        if shouldFail { throw HotkeyError.registrationFailed(-1) }
        guard combo.hasAnyModifier else { throw HotkeyError.noModifier }
        guard registered[id] == nil else { throw HotkeyError.alreadyRegistered(id: id) }
        registered[id] = (combo, action)
        registerCount += 1
    }

    public func unregister(id: String) {
        guard registered.removeValue(forKey: id) != nil else { return }
        unregisterCount += 1
    }

    public func unregisterAll() {
        unregisterCount += registered.count
        registered.removeAll()
    }

    public func isRegistered(id: String) -> Bool { registered[id] != nil }

    public func fire(id: String) {
        registered[id]?.1()
    }
}
