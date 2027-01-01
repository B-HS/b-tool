import AppKit

enum InterfaceLanguage: String, CaseIterable {
    case system
    case ko
    case en
    case ja

    private static let defaultsKey = "AppleLanguages"
    private static let choiceKey = "hub.language"
    static let atLaunch = current

    var label: LocalizedStringResource {
        switch self {
        case .system: "시스템 설정"
        case .ko: .verbatim("한국어")
        case .en: .verbatim("English")
        case .ja: .verbatim("日本語")
        }
    }

    static var current: InterfaceLanguage {
        UserDefaults.standard.string(forKey: choiceKey).flatMap(InterfaceLanguage.init) ?? .system
    }

    func apply() {
        UserDefaults.standard.set(rawValue, forKey: Self.choiceKey)
        if self == .system {
            UserDefaults.standard.removeObject(forKey: Self.defaultsKey)
        } else {
            UserDefaults.standard.set([rawValue], forKey: Self.defaultsKey)
        }
    }
}

@MainActor
enum AppRelaunch {
    static func relaunch() {
        let script = Process()
        script.executableURL = URL(filePath: "/bin/sh")
        script.arguments = ["-c", "while kill -0 \"$0\" 2>/dev/null; do sleep 0.1; done; open \"$1\"", "\(ProcessInfo.processInfo.processIdentifier)", Bundle.main.bundlePath]
        do {
            try script.run()
        } catch {
            return
        }
        NSApplication.shared.terminate(nil)
    }
}
