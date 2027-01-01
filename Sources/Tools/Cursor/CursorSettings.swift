import AppKit
import Observation

@MainActor
@Observable
final class CursorSettings {
    static let radiusRange = 20.0...400.0
    static let opacityRange = 0.1...1.0
    static let defaultShortcut = Shortcut(keyCode: 122, flags: [.command, .option])

    private enum Key {
        static let radius = "cs.radius"
        static let color = "cs.color"
        static let opacity = "cs.opacity"
        static let patternPath = "cs.patternPath"
        static let usesPattern = "cs.usePattern"
        static let coversAllScreens = "cs.allScreens"
        static let shortcut = "cs.hotKey"
    }

    private static let shortcutSeparator: Character = ":"

    private let defaults: UserDefaults

    var radius: Double {
        didSet { defaults.set(radius, forKey: Key.radius) }
    }

    var opacity: Double {
        didSet { defaults.set(opacity, forKey: Key.opacity) }
    }

    var color: NSColor {
        didSet {
            let data = try? NSKeyedArchiver.archivedData(withRootObject: color, requiringSecureCoding: true)
            defaults.set(data, forKey: Key.color)
        }
    }

    var usesPattern: Bool {
        didSet { defaults.set(usesPattern, forKey: Key.usesPattern) }
    }

    var patternPath: String? {
        didSet { defaults.set(patternPath, forKey: Key.patternPath) }
    }

    var coversAllScreens: Bool {
        didSet { defaults.set(coversAllScreens, forKey: Key.coversAllScreens) }
    }

    var shortcut: Shortcut {
        didSet { defaults.set(Self.encode(shortcut), forKey: Key.shortcut) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        radius = (defaults.object(forKey: Key.radius) as? Double ?? 90).clamped(to: Self.radiusRange)
        opacity = (defaults.object(forKey: Key.opacity) as? Double ?? 0.75).clamped(to: Self.opacityRange)
        color = defaults.data(forKey: Key.color)
            .flatMap { try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: $0) } ?? .black
        usesPattern = defaults.bool(forKey: Key.usesPattern)
        patternPath = defaults.string(forKey: Key.patternPath)
        coversAllScreens = defaults.object(forKey: Key.coversAllScreens) as? Bool ?? true
        shortcut = defaults.string(forKey: Key.shortcut).flatMap(Self.decode) ?? Self.defaultShortcut
    }

    var pattern: NSImage? {
        usesPattern ? patternPath.flatMap(NSImage.init(contentsOfFile:)) : nil
    }

    private static func encode(_ shortcut: Shortcut) -> String {
        let flags = NSEvent.ModifierFlags(carbonModifiers: shortcut.modifiers)
        return "\(shortcut.keyCode)\(shortcutSeparator)\(flags.rawValue)"
    }

    private static func decode(_ text: String) -> Shortcut? {
        let parts = text.split(separator: shortcutSeparator)
        guard parts.count == 2, let keyCode = UInt32(parts[0]), let flags = UInt(parts[1]) else {
            return nil
        }
        let shortcut = Shortcut(keyCode: keyCode, flags: NSEvent.ModifierFlags(rawValue: flags))
        return shortcut.isValid ? shortcut : nil
    }
}

extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
