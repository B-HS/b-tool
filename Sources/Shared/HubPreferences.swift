import Foundation
import Observation

enum MenuBarFace: String, CaseIterable {
    case app
    case volumeSymbol
    case volumePercent
}

@MainActor
@Observable
final class HubPreferences {
    private static let showsMenuBarIconKey = "hub.showsMenuBarIcon"
    private static let menuBarFaceKey = "hub.menuBarFace"
    private static let importedLegacyKey = "hub.didImportLegacySettings"

    private let defaults: UserDefaults
    private var enabledTools: [Tool: Bool]

    var showsMenuBarIcon: Bool {
        didSet { defaults.set(showsMenuBarIcon, forKey: Self.showsMenuBarIconKey) }
    }

    var menuBarFace: MenuBarFace {
        didSet { defaults.set(menuBarFace.rawValue, forKey: Self.menuBarFaceKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        showsMenuBarIcon = defaults.object(forKey: Self.showsMenuBarIconKey) as? Bool ?? true
        menuBarFace = defaults.string(forKey: Self.menuBarFaceKey).flatMap(MenuBarFace.init) ?? .app
        enabledTools = Tool.allCases.reduce(into: [:]) { result, tool in
            result[tool] = defaults.object(forKey: Self.enabledKey(tool)) as? Bool
        }
    }

    var didImportLegacySettings: Bool {
        get { defaults.bool(forKey: Self.importedLegacyKey) }
        set { defaults.set(newValue, forKey: Self.importedLegacyKey) }
    }

    func isEnabled(_ tool: Tool) -> Bool {
        enabledTools[tool] ?? (tool != .usage)
    }

    func setEnabled(_ isEnabled: Bool, for tool: Tool) {
        enabledTools[tool] = isEnabled
        defaults.set(isEnabled, forKey: Self.enabledKey(tool))
    }

    private static func enabledKey(_ tool: Tool) -> String {
        "hub.tool.\(tool.rawValue).isEnabled"
    }
}
