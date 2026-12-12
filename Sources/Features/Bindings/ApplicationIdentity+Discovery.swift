import AppKit
import GestureCore

extension ApplicationIdentity {
    private static let applicationExtension = ".app"

    init?(applicationURL: URL) {
        guard let bundleIdentifier = Bundle(url: applicationURL)?.bundleIdentifier else {
            return nil
        }
        let displayName = FileManager.default.displayName(atPath: applicationURL.path(percentEncoded: false))
        self.init(
            bundleIdentifier: bundleIdentifier,
            displayName: displayName.hasSuffix(Self.applicationExtension)
                ? String(displayName.dropLast(Self.applicationExtension.count))
                : displayName
        )
    }

    @MainActor
    static var runningRegularApplications: [ApplicationIdentity] {
        let ownBundleIdentifier = Bundle.main.bundleIdentifier
        let identities = NSWorkspace.shared.runningApplications.compactMap { application -> ApplicationIdentity? in
            guard application.activationPolicy == .regular,
                  let bundleIdentifier = application.bundleIdentifier,
                  bundleIdentifier != ownBundleIdentifier else {
                return nil
            }
            return ApplicationIdentity(
                bundleIdentifier: bundleIdentifier,
                displayName: application.localizedName ?? bundleIdentifier
            )
        }
        return identities.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }

    @MainActor
    var icon: NSImage {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
            return NSWorkspace.shared.icon(for: .application)
        }
        return NSWorkspace.shared.icon(forFile: url.path(percentEncoded: false))
    }
}
