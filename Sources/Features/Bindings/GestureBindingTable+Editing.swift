import GestureCore

enum BindingScope: Hashable {
    case allApplications
    case application(bundleIdentifier: String)

    var bundleIdentifier: String? {
        guard case .application(let bundleIdentifier) = self else {
            return nil
        }
        return bundleIdentifier
    }
}

enum BindingCheckState: Equatable {
    case on
    case off
    case mixed
}

extension GestureBindingTable {
    var isEmpty: Bool {
        global.isEmpty && applications.isEmpty
    }

    func contains(_ scope: BindingScope) -> Bool {
        scope == .allApplications || applicationBindings(for: scope.bundleIdentifier) != nil
    }

    func binding(for gesture: Gesture, in scope: BindingScope) -> GestureBinding? {
        bindings(in: scope)?[gesture]
    }

    func checkState(of scope: BindingScope) -> BindingCheckState {
        var states = bindings(in: scope)?.values.map(\.isEnabled) ?? []
        if let unassigned = applicationBindings(for: scope.bundleIdentifier)?.unassignedGestures {
            states.append(unassigned.isEnabled)
        }
        if !states.isEmpty, states.allSatisfy({ $0 }) {
            return .on
        }
        return states.contains(true) ? .mixed : .off
    }

    mutating func select(_ choice: ActionChoice, for gesture: Gesture, in scope: BindingScope) {
        switch choice {
        case .allApplicationsSetting:
            updateBindings(in: scope) { $0[gesture] = nil }
        case .doNothing where scope == .allApplications:
            updateBindings(in: scope) { $0[gesture] = nil }
        case .doNothing:
            setAction(.none, for: gesture, in: scope)
        case .builtIn(let action):
            setAction(.builtIn(action), for: gesture, in: scope)
        case .custom(let action):
            setAction(action, for: gesture, in: scope)
        case .requestCustom:
            return
        }
    }

    mutating func setAction(_ action: GestureAction, for gesture: Gesture, in scope: BindingScope) {
        updateBindings(in: scope) { $0[gesture] = GestureBinding(action) }
    }

    mutating func setBindingEnabled(_ isEnabled: Bool, for gesture: Gesture, in scope: BindingScope) {
        updateBindings(in: scope) { $0[gesture]?.isEnabled = isEnabled }
    }

    mutating func setUnassignedGesturesEnabled(_ isEnabled: Bool, inApplication bundleIdentifier: String) {
        updateApplication(bundleIdentifier) { application in
            application.unassignedGestures = UnassignedGesturesEntry(isEnabled: isEnabled)
        }
    }

    mutating func toggleAll(in scope: BindingScope) {
        let isEnabled = checkState(of: scope) != .on
        updateBindings(in: scope) { bindings in
            for gesture in bindings.keys {
                bindings[gesture]?.isEnabled = isEnabled
            }
        }
        if let bundleIdentifier = scope.bundleIdentifier {
            updateApplication(bundleIdentifier) { application in
                application.unassignedGestures?.isEnabled = isEnabled
            }
        }
    }

    mutating func addApplication(_ application: ApplicationIdentity) {
        guard applicationBindings(for: application.bundleIdentifier) == nil else {
            return
        }
        applications.append(ApplicationGestureBindings(application: application))
    }

    mutating func removeApplication(bundleIdentifier: String) {
        applications.removeAll { $0.application.bundleIdentifier == bundleIdentifier }
    }

    private func bindings(in scope: BindingScope) -> [Gesture: GestureBinding]? {
        guard let bundleIdentifier = scope.bundleIdentifier else {
            return global
        }
        return applicationBindings(for: bundleIdentifier)?.bindings
    }

    private mutating func updateBindings(in scope: BindingScope, _ change: (inout [Gesture: GestureBinding]) -> Void) {
        guard let bundleIdentifier = scope.bundleIdentifier else {
            change(&global)
            return
        }
        updateApplication(bundleIdentifier) { change(&$0.bindings) }
    }

    private mutating func updateApplication(
        _ bundleIdentifier: String,
        _ change: (inout ApplicationGestureBindings<Gesture>) -> Void
    ) {
        guard let index = applications.firstIndex(where: { $0.application.bundleIdentifier == bundleIdentifier }) else {
            return
        }
        change(&applications[index])
    }
}
