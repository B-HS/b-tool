import GestureCore

enum CustomActionKind: Hashable, CaseIterable {
    case keyboardShortcut
    case launchApplication
    case openFile
    case openWebsite
}

enum ActionChoice: Hashable {
    case allApplicationsSetting
    case doNothing
    case builtIn(BuiltInAction)
    case custom(GestureAction)
    case requestCustom(CustomActionKind)
}

struct ActionSection: Identifiable {
    let category: BuiltInActionCategory
    let actions: [BuiltInAction]

    var id: BuiltInActionCategory {
        category
    }
}

struct ActionPickerOptions {
    static let safariBundleIdentifier = "com.apple.Safari"

    let gesture: GestureID
    let scope: BindingScope

    var offersAllApplicationsSetting: Bool {
        scope != .allApplications
    }

    var offersCustomActions: Bool {
        guard case .trackpad(let trackpadGesture) = gesture else {
            return true
        }
        return trackpadGesture.requiredAction == nil
    }

    func isOffered(_ action: BuiltInAction) -> Bool {
        guard GestureAction.builtIn(action).isAllowed(for: gesture) else {
            return false
        }
        switch gesture {
        case .character:
            return action.isOfferedForCharacterGestures
        case .trackpad:
            return action != .selectTabAboveCursor || scope.bundleIdentifier == Self.safariBundleIdentifier
        }
    }

    func sections(keeping current: ActionChoice) -> [ActionSection] {
        BuiltInActionCategory.allCases.compactMap { category in
            let actions = BuiltInAction.allCases.filter { action in
                action.category == category && (isOffered(action) || current == .builtIn(action))
            }
            return actions.isEmpty ? nil : ActionSection(category: category, actions: actions)
        }
    }

    func choice(for binding: GestureBinding?) -> ActionChoice {
        guard let action = binding?.action else {
            return offersAllApplicationsSetting ? .allApplicationsSetting : .doNothing
        }
        switch action {
        case .none:
            return .doNothing
        case .builtIn(let builtInAction):
            return .builtIn(builtInAction)
        case .keyboardShortcut, .launchApplication, .openFile, .openURL:
            return .custom(action)
        }
    }
}
