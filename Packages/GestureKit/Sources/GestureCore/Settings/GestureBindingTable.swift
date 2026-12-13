import Foundation

/// A gesture type that can key a ``GestureBindingTable``.
public protocol BindableGesture: Hashable, Sendable, Codable, CodingKeyRepresentable, CaseIterable {
    var gestureID: GestureID { get }
}

extension TrackpadGesture: BindableGesture {
    public var gestureID: GestureID {
        .trackpad(self)
    }
}

extension CharacterGesture: BindableGesture {
    public var gestureID: GestureID {
        .character(self)
    }
}

/// One gesture-to-action assignment with its enable checkbox.
public struct GestureBinding: Hashable, Sendable, Codable {
    public var action: GestureAction
    public var isEnabled: Bool

    public init(_ action: GestureAction, isEnabled: Bool = true) {
        self.action = action
        self.isEnabled = isEnabled
    }
}

/// The "All Unassigned Gestures" entry of an application. When enabled it maps every gesture without
/// its own enabled binding in that application to ``GestureAction/none``.
public struct UnassignedGesturesEntry: Hashable, Sendable, Codable {
    public var isEnabled: Bool

    public init(isEnabled: Bool = true) {
        self.isEnabled = isEnabled
    }
}

/// Per-application overrides. A gesture appears at most once because bindings are keyed by gesture.
///
/// Decoding drops bindings with an unknown gesture key or an undecodable action instead of failing.
public struct ApplicationGestureBindings<Gesture: BindableGesture>: Hashable, Sendable, Codable, Identifiable {
    public var application: ApplicationIdentity
    public var bindings: [Gesture: GestureBinding]
    public var unassignedGestures: UnassignedGesturesEntry?

    public var id: String {
        application.bundleIdentifier
    }

    public init(
        application: ApplicationIdentity,
        bindings: [Gesture: GestureBinding] = [:],
        unassignedGestures: UnassignedGesturesEntry? = nil
    ) {
        self.application = application
        self.bindings = bindings
        self.unassignedGestures = unassignedGestures
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        application = try container.decode(ApplicationIdentity.self, forKey: .application)
        bindings = container.decodeLossyBindings(of: Gesture.self, forKey: .bindings) ?? [:]
        unassignedGestures = container.decodeLeniently(UnassignedGesturesEntry.self, forKey: .unassignedGestures)
    }
}

/// The "All Applications" bindings plus ordered per-application overrides for one gesture type.
///
/// Decoding drops unknown gestures, undecodable actions and application entries without an identity
/// instead of failing, so a file written by a newer version keeps everything this version understands.
/// It also keeps only the first entry for each bundle identifier, the one that resolution and editing use.
public struct GestureBindingTable<Gesture: BindableGesture>: Hashable, Sendable, Codable {
    public var global: [Gesture: GestureBinding]
    public var applications: [ApplicationGestureBindings<Gesture>]

    public init(global: [Gesture: GestureBinding] = [:], applications: [ApplicationGestureBindings<Gesture>] = []) {
        self.global = global
        self.applications = applications
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        global = container.decodeLossyBindings(of: Gesture.self, forKey: .global) ?? [:]
        var decodedBundleIdentifiers = Set<String>()
        applications = (container.decodeLossyArray(of: ApplicationGestureBindings<Gesture>.self, forKey: .applications)
            ?? []).filter { decodedBundleIdentifiers.insert($0.id).inserted }
    }

    /// Every binding in the table: the global bindings followed by each application's bindings.
    public var allBindings: [GestureBinding] {
        Array(global.values) + applications.flatMap(\.bindings.values)
    }

    public func applicationBindings(for bundleIdentifier: String?) -> ApplicationGestureBindings<Gesture>? {
        guard let bundleIdentifier else {
            return nil
        }
        return applications.first { $0.application.bundleIdentifier == bundleIdentifier }
    }

    /// Resolves the action for `gesture` in the application with `bundleIdentifier`.
    ///
    /// 1. The application's enabled binding for the gesture.
    /// 2. Otherwise ``GestureAction/none`` when the application's unassigned-gestures entry is enabled.
    /// 3. Otherwise the enabled global binding.
    /// 4. Otherwise `nil` (nothing is bound).
    public func resolvedAction(for gesture: Gesture, in bundleIdentifier: String?) -> GestureAction? {
        if let application = applicationBindings(for: bundleIdentifier) {
            if let binding = application.bindings[gesture], binding.isEnabled {
                return binding.action
            }
            if application.unassignedGestures?.isEnabled == true {
                return GestureAction.none
            }
        }
        guard let binding = global[gesture], binding.isEnabled else {
            return nil
        }
        return binding.action
    }
}
