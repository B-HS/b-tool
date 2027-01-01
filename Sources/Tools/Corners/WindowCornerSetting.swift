import Foundation

struct WindowCornerSetting {
    enum State: Equatable {
        case systemDefault
        case uniform(Double)
        case partial
    }

    static let keys = ["NSConvolutionOverride1", "NSConvolutionOverride2"]
    static let squareRadius = 0.01
    static let minimumVersion = OperatingSystemVersion(majorVersion: 26, minorVersion: 4, patchVersion: 0)

    var application: CFString = kCFPreferencesAnyApplication
    var isSupported = ProcessInfo.processInfo.isOperatingSystemAtLeast(minimumVersion)

    func read() -> State {
        synchronize()
        let radii = Self.keys.map { key in
            let value = CFPreferencesCopyValue(key as CFString, application, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
            return (value as? NSNumber)?.doubleValue
        }
        guard let first = radii[0], radii.allSatisfy({ $0 == first }) else {
            return radii.allSatisfy { $0 == nil } ? .systemDefault : .partial
        }
        return .uniform(first)
    }

    func apply(radius: Double) -> Bool {
        write(NSNumber(value: max(radius, Self.squareRadius)))
    }

    func restoreDefault() -> Bool {
        write(nil)
    }

    private func write(_ value: NSNumber?) -> Bool {
        guard isSupported else {
            return false
        }
        for key in Self.keys {
            CFPreferencesSetValue(key as CFString, value, application, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        }
        return synchronize()
    }

    @discardableResult
    private func synchronize() -> Bool {
        CFPreferencesSynchronize(application, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }
}
