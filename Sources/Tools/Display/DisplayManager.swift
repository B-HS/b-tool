import AppKit
import CoreGraphics
import DisplayKit
import RotationBridge

struct DisplayInfo: Equatable, Identifiable {
    let id: CGDirectDisplayID
    let name: String
    let isBuiltIn: Bool
    let rotation: RotationAngle
}

enum DisplayRotationError: LocalizedError {
    case enumerationFailed
    case requestFailed(Int32)
    case changeNotObserved

    var errorDescription: String? {
        switch self {
        case .enumerationFailed:
            String(localized: "연결된 디스플레이를 확인하지 못했습니다.")
        case .requestFailed(let code):
            String(localized: "macOS 가 회전 요청을 받아들이지 않았습니다. (\(Int(code)))")
        case .changeNotObserved:
            String(localized: "화면이 돌아가지 않았습니다. 이 디스플레이가 회전을 지원하는지 확인하세요.")
        }
    }
}

@MainActor
protocol DisplayRotating {
    func onlineDisplays() throws -> [DisplayInfo]
    func currentRotation(of display: CGDirectDisplayID) -> RotationAngle
    func setRotation(_ angle: RotationAngle, for display: CGDirectDisplayID) throws
}

@MainActor
struct DisplayManager: DisplayRotating {
    func onlineDisplays() throws -> [DisplayInfo] {
        var count: UInt32 = 0
        guard CGGetOnlineDisplayList(0, nil, &count) == .success else {
            throw DisplayRotationError.enumerationFailed
        }
        var identifiers = [CGDirectDisplayID](repeating: 0, count: Int(count))
        guard CGGetOnlineDisplayList(count, &identifiers, &count) == .success else {
            throw DisplayRotationError.enumerationFailed
        }
        let names = NSScreen.screens.reduce(into: [CGDirectDisplayID: String]()) { names, screen in
            names[screen.displayIdentifier] = screen.localizedName
        }
        return identifiers.prefix(Int(count)).enumerated()
            .map { index, identifier in
                let isBuiltIn = CGDisplayIsBuiltin(identifier) != 0
                let fallback = isBuiltIn ? String(localized: "내장 디스플레이") : String(localized: "디스플레이 \(index + 1)")
                return DisplayInfo(
                    id: identifier,
                    name: names[identifier] ?? fallback,
                    isBuiltIn: isBuiltIn,
                    rotation: currentRotation(of: identifier)
                )
            }
            .sorted { first, second in
                first.isBuiltIn == second.isBuiltIn
                    ? first.name.localizedStandardCompare(second.name) == .orderedAscending
                    : first.isBuiltIn
            }
    }

    func currentRotation(of display: CGDirectDisplayID) -> RotationAngle {
        .nearest(to: CGDisplayRotation(display))
    }

    func setRotation(_ angle: RotationAngle, for display: CGDirectDisplayID) throws {
        let status = RBSetDisplayRotation(display, Int32(angle.rawValue))
        guard status == 0 else {
            throw DisplayRotationError.requestFailed(status)
        }
    }
}
