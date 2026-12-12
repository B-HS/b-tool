import Foundation

/// Everything a recognizer needs besides touch input. The system layer rebuilds it whenever settings,
/// the application under the cursor, or the frontmost application change, and passes it with
/// ``GestureRecognizer/configure(_:)``.
public struct GestureRecognizerConfiguration: Hashable, Sendable {
    public static let disabled = GestureRecognizerConfiguration(
        isEnabled: false,
        parameters: .defaults,
        characterRecognition: .defaults,
        availableGestures: []
    )

    /// When `false` the recognizer emits nothing and ends any active continuous gesture.
    public var isEnabled: Bool
    public var parameters: RecognitionParameters
    public var characterRecognition: CharacterRecognitionSettings
    /// Gestures that currently have an effective action for their target application.
    ///
    /// The recognizer must not start window manipulation unless ``TrackpadGesture/oneFixOneSlide`` is in
    /// this set, and must not start auto scroll unless the matching side scroll gesture is in it. The set
    /// gates only the start: a mode already in progress continues when the set changes, because the system
    /// layer rebuilds it whenever the application under the cursor changes. The recognizer may use the set
    /// to skip or disambiguate discrete gestures. The system layer may remove gestures for context rules,
    /// for example One-Fix One-Slide over an empty Finder area.
    public var availableGestures: Set<GestureID>

    public init(
        isEnabled: Bool,
        parameters: RecognitionParameters,
        characterRecognition: CharacterRecognitionSettings,
        availableGestures: Set<GestureID>
    ) {
        self.isEnabled = isEnabled
        self.parameters = parameters
        self.characterRecognition = characterRecognition
        self.availableGestures = availableGestures
    }

    public init(settings: GestureSettings, cursorBundleIdentifier: String?, frontmostBundleIdentifier: String?) {
        self.init(
            isEnabled: settings.isRecognitionActive,
            parameters: settings.recognition,
            characterRecognition: settings.characterRecognition,
            availableGestures: settings.availableGestures(
                cursorBundleIdentifier: cursorBundleIdentifier,
                frontmostBundleIdentifier: frontmostBundleIdentifier
            )
        )
    }
}
