import Foundation
import GestureCore

struct TrackedFinger: Hashable, Sendable {
    let id: Int
    let contactID: Int
    let landingTime: TimeInterval
    let landingPosition: TouchPoint
    var position: TouchPoint
    var peakSize: Double
    var axisDifference: Double
    var majorAxis: Double
    var angle: Double
    var phase: TouchPhase
}

struct PreparedFrame: Hashable, Sendable {
    static let empty = PreparedFrame(timestamp: 0, fingers: [], unfilteredFingers: [], surface: nil)

    let timestamp: TimeInterval
    let fingers: [TrackedFinger]
    let unfilteredFingers: [TrackedFinger]
    let surface: TouchSurface?

    var count: Int {
        fingers.count
    }

    var ids: Set<Int> {
        Set(fingers.map(\.id))
    }

    var byDiagonalRank: [TrackedFinger] {
        fingers.sorted { $0.position.diagonalRank < $1.position.diagonalRank }
    }

    func finger(_ id: Int) -> TrackedFinger? {
        fingers.first { $0.id == id }
    }
}

struct TouchPreprocessor: Sendable {
    private var ownerDeviceID: TouchDeviceID?
    private var devicesIgnoredUntilLift: Set<TouchDeviceID> = []
    private var trackedFingers: [TrackedFinger] = []
    private var nextFingerID = 0
    private var bottomThumbID: Int?

    mutating func prepare(_ frame: TouchFrame, handedness: Handedness) -> PreparedFrame? {
        let contacts = frame.contacts.filter(\.phase.isInContact)
        let isOwnedElsewhere = ownerDeviceID.map { $0 != frame.deviceID } ?? false
        guard !isOwnedElsewhere, !devicesIgnoredUntilLift.contains(frame.deviceID) else {
            if contacts.isEmpty {
                devicesIgnoredUntilLift.remove(frame.deviceID)
            } else {
                devicesIgnoredUntilLift.insert(frame.deviceID)
            }
            return nil
        }
        guard !contacts.isEmpty else {
            ownerDeviceID = nil
            forgetFingers()
            return PreparedFrame(timestamp: frame.timestamp, fingers: [], unfilteredFingers: [], surface: frame.surface)
        }
        ownerDeviceID = frame.deviceID
        trackedFingers = contacts.map { track($0, at: frame.timestamp, handedness: handedness) }
        return PreparedFrame(
            timestamp: frame.timestamp,
            fingers: removingThumbs(from: trackedFingers),
            unfilteredFingers: trackedFingers,
            surface: frame.surface
        )
    }

    mutating func forgetFingers() {
        trackedFingers = []
        bottomThumbID = nil
    }

    private mutating func track(_ contact: TouchContact, at timestamp: TimeInterval, handedness: Handedness) -> TrackedFinger {
        let position = contact.position.mirrored(for: handedness)
        let axisDifference = contact.majorAxis - contact.minorAxis
        if var finger = trackedFingers.first(where: { $0.contactID == contact.id }),
           !(contact.phase == .makeTouch && finger.phase == .breakTouch) {
            finger.position = position
            finger.peakSize = max(finger.peakSize, contact.size)
            finger.axisDifference = axisDifference
            finger.majorAxis = contact.majorAxis
            finger.angle = contact.angle
            finger.phase = contact.phase
            return finger
        }
        nextFingerID += 1
        return TrackedFinger(
            id: nextFingerID,
            contactID: contact.id,
            landingTime: timestamp,
            landingPosition: position,
            position: position,
            peakSize: contact.size,
            axisDifference: axisDifference,
            majorAxis: contact.majorAxis,
            angle: contact.angle,
            phase: contact.phase
        )
    }

    private mutating func removingThumbs(from fingers: [TrackedFinger]) -> [TrackedFinger] {
        if let bottomThumbID, !fingers.contains(where: { $0.id == bottomThumbID }) {
            self.bottomThumbID = nil
        }
        if bottomThumbID == nil {
            bottomThumbID = Self.bottomThumb(in: fingers)?.id
        }
        let visible = fingers.filter { $0.id != bottomThumbID }
        guard let sideThumb = Self.sideThumb(in: visible) else {
            return visible
        }
        return visible.filter { $0.id != sideThumb.id }
    }

    private static func bottomThumb(in fingers: [TrackedFinger]) -> TrackedFinger? {
        let suspects = fingers.filter {
            $0.position.y < GestureThresholds.thumbEdgeBand
                || $0.axisDifference >= GestureThresholds.palmMinimumAxisDifference
        }
        guard fingers.count >= 2, suspects.count == 1, let suspect = suspects.first,
              let lowestOtherY = fingers.filter({ $0.id != suspect.id }).map(\.position.y).min(),
              lowestOtherY - suspect.position.y >= GestureThresholds.bottomThumbMinimumDrop else {
            return nil
        }
        return suspect
    }

    private static func sideThumb(in fingers: [TrackedFinger]) -> TrackedFinger? {
        let suspects = fingers.filter { $0.position.x < GestureThresholds.thumbEdgeBand }
        guard fingers.count >= 2, suspects.count == 1, let suspect = suspects.first,
              let nearestGap = fingers.filter({ $0.id != suspect.id })
                  .map({ abs($0.position.x - suspect.position.x) })
                  .min(),
              nearestGap >= GestureThresholds.sideThumbMinimumGap else {
            return nil
        }
        return suspect
    }
}
