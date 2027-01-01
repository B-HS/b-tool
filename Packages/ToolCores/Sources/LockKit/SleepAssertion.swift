import Foundation
import IOKit
import IOKit.pwr_mgt

public protocol SleepAsserting: AnyObject {
    var isAsserted: Bool { get }
    func assertNoSleep(reason: String) throws
    func release()
}

public enum SleepAssertionError: Error, Equatable {
    case alreadyAsserted
    case failedToCreate(IOReturn, assertion: String)
}

public final class IOPMSleepAssertion: SleepAsserting {
    private var idSystemIdle: IOPMAssertionID = 0
    private var idDisplayIdle: IOPMAssertionID = 0
    private var idSystemForce: IOPMAssertionID = 0
    public private(set) var isAsserted = false

    public init() {}

    deinit {
        if isAsserted { release() }
    }

    public func assertNoSleep(reason: String) throws {
        guard !isAsserted else { throw SleepAssertionError.alreadyAsserted }
        let cfReason = reason as CFString

        let r1 = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            cfReason,
            &idSystemIdle
        )
        guard r1 == kIOReturnSuccess else {
            throw SleepAssertionError.failedToCreate(r1, assertion: "PreventUserIdleSystemSleep")
        }

        let r2 = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventUserIdleDisplaySleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            cfReason,
            &idDisplayIdle
        )
        guard r2 == kIOReturnSuccess else {
            IOPMAssertionRelease(idSystemIdle); idSystemIdle = 0
            throw SleepAssertionError.failedToCreate(r2, assertion: "PreventUserIdleDisplaySleep")
        }

        let r3 = IOPMAssertionCreateWithName(
            kIOPMAssertionTypePreventSystemSleep as CFString,
            IOPMAssertionLevel(kIOPMAssertionLevelOn),
            cfReason,
            &idSystemForce
        )
        guard r3 == kIOReturnSuccess else {
            IOPMAssertionRelease(idSystemIdle); idSystemIdle = 0
            IOPMAssertionRelease(idDisplayIdle); idDisplayIdle = 0
            throw SleepAssertionError.failedToCreate(r3, assertion: "PreventSystemSleep")
        }

        isAsserted = true
    }

    public func release() {
        guard isAsserted else { return }
        if idSystemIdle != 0 { IOPMAssertionRelease(idSystemIdle); idSystemIdle = 0 }
        if idDisplayIdle != 0 { IOPMAssertionRelease(idDisplayIdle); idDisplayIdle = 0 }
        if idSystemForce != 0 { IOPMAssertionRelease(idSystemForce); idSystemForce = 0 }
        isAsserted = false
    }
}

public final class MockSleepAsserter: SleepAsserting {
    public var isAsserted = false
    public var assertCount = 0
    public var releaseCount = 0
    public var shouldFail = false
    public var lastReason: String?

    public init() {}

    public func assertNoSleep(reason: String) throws {
        if shouldFail {
            throw SleepAssertionError.failedToCreate(kIOReturnError, assertion: "mock")
        }
        guard !isAsserted else { throw SleepAssertionError.alreadyAsserted }
        lastReason = reason
        assertCount += 1
        isAsserted = true
    }

    public func release() {
        guard isAsserted else { return }
        releaseCount += 1
        isAsserted = false
    }
}
