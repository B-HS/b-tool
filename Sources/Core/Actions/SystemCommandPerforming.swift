import Foundation
import GestureCore

enum SystemCommand: Hashable, Sendable {
    case showDesktop
    case missionControl
    case applicationWindows
    case launchpad
    case applicationSwitcher

    private static let missionControlPath = "/System/Applications/Mission Control.app"
    private static let appsPath = "/System/Applications/Apps.app"

    var dockNotificationName: String {
        switch self {
        case .showDesktop:
            "com.apple.showdesktop.awake"
        case .missionControl:
            "com.apple.expose.awake"
        case .applicationWindows:
            "com.apple.expose.front.awake"
        case .launchpad:
            "com.apple.launchpad.toggle"
        case .applicationSwitcher:
            "com.apple.appswitcher.awake"
        }
    }

    var fallbackLaunch: (applicationPath: String, arguments: [String])? {
        switch self {
        case .missionControl:
            (Self.missionControlPath, ["0"])
        case .showDesktop:
            (Self.missionControlPath, ["1"])
        case .applicationWindows:
            (Self.missionControlPath, ["2"])
        case .launchpad:
            (Self.appsPath, [])
        case .applicationSwitcher:
            nil
        }
    }
}

@MainActor
protocol SystemCommandPerforming: AnyObject {
    func send(_ command: SystemCommand) throws(ActionFailure)
    func launchApplication(_ application: ApplicationIdentity) throws(ActionFailure)
    func launchDefaultBrowser() throws(ActionFailure)
    func openFile(atPath path: String) throws(ActionFailure)
    func runScript(atPath path: String) async throws(ActionFailure)
    func openURL(_ address: String) throws(ActionFailure)
}
