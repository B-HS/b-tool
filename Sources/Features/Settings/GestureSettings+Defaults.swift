import GestureCore

extension GestureSettings {
    mutating func restoreTrackpadGestureDefaults() {
        trackpadBindings = .defaults
        actionOptions = .defaults
    }

    mutating func restoreCharacterGestureDefaults() {
        characterRecognition = .defaults
        characterBindings = .defaults
    }

    mutating func restoreRecognitionDefaults() {
        recognition = .defaults
    }
}
