import Foundation

/// Everything FourGesture persists. New settings have no bindings; the user assigns every gesture.
///
/// Decoding falls back to ``defaults`` for every missing, `null` or undecodable field, and drops unknown
/// gestures and actions inside the binding tables. It throws only when the document is not a JSON object.
public struct GestureSettings: Hashable, Sendable, Codable {
    public static let currentSchemaVersion = 1
    public static let defaults = GestureSettings()

    public var schemaVersion: Int
    /// Master switch (menu bar "Turn Off / On").
    public var isEnabled: Bool
    /// Trackpad switch, independent of the master switch.
    public var isTrackpadEnabled: Bool
    public var recognition: RecognitionParameters
    public var characterRecognition: CharacterRecognitionSettings
    public var trackpadBindings: GestureBindingTable<TrackpadGesture>
    public var characterBindings: GestureBindingTable<CharacterGesture>
    public var actionOptions: ActionOptions
    public var preferences: AppPreferences

    public init(
        schemaVersion: Int = currentSchemaVersion,
        isEnabled: Bool = true,
        isTrackpadEnabled: Bool = true,
        recognition: RecognitionParameters = .defaults,
        characterRecognition: CharacterRecognitionSettings = .defaults,
        trackpadBindings: GestureBindingTable<TrackpadGesture> = GestureBindingTable(),
        characterBindings: GestureBindingTable<CharacterGesture> = GestureBindingTable(),
        actionOptions: ActionOptions = .defaults,
        preferences: AppPreferences = .defaults
    ) {
        self.schemaVersion = schemaVersion
        self.isEnabled = isEnabled
        self.isTrackpadEnabled = isTrackpadEnabled
        self.recognition = recognition
        self.characterRecognition = characterRecognition
        self.trackpadBindings = trackpadBindings
        self.characterBindings = characterBindings
        self.actionOptions = actionOptions
        self.preferences = preferences
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = Self.defaults
        schemaVersion = container.decodeLeniently(Int.self, forKey: .schemaVersion) ?? defaults.schemaVersion
        isEnabled = container.decodeLeniently(Bool.self, forKey: .isEnabled) ?? defaults.isEnabled
        isTrackpadEnabled = container.decodeLeniently(Bool.self, forKey: .isTrackpadEnabled)
            ?? defaults.isTrackpadEnabled
        recognition = container.decodeLeniently(RecognitionParameters.self, forKey: .recognition)
            ?? defaults.recognition
        characterRecognition = container.decodeLeniently(CharacterRecognitionSettings.self, forKey: .characterRecognition)
            ?? defaults.characterRecognition
        trackpadBindings = container.decodeLeniently(GestureBindingTable<TrackpadGesture>.self, forKey: .trackpadBindings)
            ?? defaults.trackpadBindings
        characterBindings = container.decodeLeniently(
            GestureBindingTable<CharacterGesture>.self,
            forKey: .characterBindings
        ) ?? defaults.characterBindings
        actionOptions = container.decodeLeniently(ActionOptions.self, forKey: .actionOptions) ?? defaults.actionOptions
        preferences = container.decodeLeniently(AppPreferences.self, forKey: .preferences) ?? defaults.preferences
    }

    /// `true` when trackpad gestures should be recognized at all.
    public var isRecognitionActive: Bool {
        isEnabled && isTrackpadEnabled
    }

    /// Resolves the action for `gesture`. Trackpad gestures use the application under the cursor and
    /// characters use the frontmost application (``GestureID/applicationScope``). Returns `nil` when
    /// nothing is bound; ``GestureAction/none`` means the binding explicitly does nothing.
    public func resolvedAction(
        for gesture: GestureID,
        cursorBundleIdentifier: String?,
        frontmostBundleIdentifier: String?
    ) -> GestureAction? {
        switch gesture {
        case .trackpad(let trackpadGesture):
            trackpadBindings.resolvedAction(for: trackpadGesture, in: cursorBundleIdentifier)
        case .character(let characterGesture):
            characterBindings.resolvedAction(for: characterGesture, in: frontmostBundleIdentifier)
        }
    }

    /// Gestures whose resolved action does something and is allowed for that gesture.
    public func availableGestures(
        cursorBundleIdentifier: String?,
        frontmostBundleIdentifier: String?
    ) -> Set<GestureID> {
        Set(GestureID.allCases.filter { gesture in
            guard let action = resolvedAction(
                for: gesture,
                cursorBundleIdentifier: cursorBundleIdentifier,
                frontmostBundleIdentifier: frontmostBundleIdentifier
            ) else {
                return false
            }
            return action != .none && action.isAllowed(for: gesture)
        })
    }
}
