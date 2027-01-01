import Foundation

struct LegacyImport {
    private struct FileCopy {
        let source: String
        let destination: String
    }

    private static let files = [
        FileCopy(source: "FourGesture/settings.json", destination: "gestures.json"),
        FileCopy(source: "VSLight/settings.json", destination: "sound.json"),
        FileCopy(source: "com.hyunseokbyun.indou/settings.json", destination: "switcher.json"),
    ]

    private static let defaultsKeys: [String: [String]] = [
        "com.hyunseokbyun.cursorspotlight": [
            "cs.radius", "cs.color", "cs.opacity", "cs.patternPath", "cs.usePattern", "cs.allScreens", "cs.hotKey",
        ],
        "com.gkn.screenlock": ["screenlock.lockHotkey"],
        "net.gumyo.usager": [
            "usager.panelSide", "usager.panelHeightOverride", "usager.panelHorizontalOffset", "usager.panelOpacity",
            "usager.refreshInterval",
        ],
    ]

    static let usageAccountsPath = "Usager/accounts.json"

    let applicationSupport: URL
    let defaults: UserDefaults
    let readLegacyValue: (_ domain: String, _ key: String) -> Any?

    init(
        applicationSupport: URL = .applicationSupportDirectory,
        defaults: UserDefaults = .standard,
        readLegacyValue: @escaping (_ domain: String, _ key: String) -> Any? = { domain, key in
            CFPreferencesCopyAppValue(key as CFString, domain as CFString)
        }
    ) {
        self.applicationSupport = applicationSupport
        self.defaults = defaults
        self.readLegacyValue = readLegacyValue
    }

    var hasUsageAccounts: Bool {
        FileManager.default.fileExists(atPath: applicationSupport.appending(path: Self.usageAccountsPath).path)
    }

    func run() {
        copyFiles()
        copyDefaults()
    }

    private func copyFiles() {
        let directory = applicationSupport.appending(path: "b-tool")
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        for file in Self.files {
            let destination = directory.appending(path: file.destination)
            guard !FileManager.default.fileExists(atPath: destination.path) else {
                continue
            }
            try? FileManager.default.copyItem(at: applicationSupport.appending(path: file.source), to: destination)
        }
    }

    private func copyDefaults() {
        for (domain, keys) in Self.defaultsKeys {
            for key in keys where defaults.object(forKey: key) == nil {
                if let value = readLegacyValue(domain, key) {
                    defaults.set(value, forKey: key)
                }
            }
        }
    }
}
