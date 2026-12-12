import Foundation

/// Options for drawn character gestures on the trackpad.
public struct CharacterRecognitionSettings: Hashable, Sendable, Codable {
    public static let defaults = CharacterRecognitionSettings()

    public var isEnabled: Bool
    public var isOneFingerDrawingEnabled: Bool
    public var isTwoFingerDrawingEnabled: Bool
    /// Whether the drawing overlay shows the stroke while drawing.
    public var showsStrokes: Bool

    public init(
        isEnabled: Bool = false,
        isOneFingerDrawingEnabled: Bool = false,
        isTwoFingerDrawingEnabled: Bool = true,
        showsStrokes: Bool = true
    ) {
        self.isEnabled = isEnabled
        self.isOneFingerDrawingEnabled = isOneFingerDrawingEnabled
        self.isTwoFingerDrawingEnabled = isTwoFingerDrawingEnabled
        self.showsStrokes = showsStrokes
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = Self.defaults
        isEnabled = container.decodeLeniently(Bool.self, forKey: .isEnabled) ?? defaults.isEnabled
        isOneFingerDrawingEnabled = container.decodeLeniently(Bool.self, forKey: .isOneFingerDrawingEnabled)
            ?? defaults.isOneFingerDrawingEnabled
        isTwoFingerDrawingEnabled = container.decodeLeniently(Bool.self, forKey: .isTwoFingerDrawingEnabled)
            ?? defaults.isTwoFingerDrawingEnabled
        showsStrokes = container.decodeLeniently(Bool.self, forKey: .showsStrokes) ?? defaults.showsStrokes
    }
}
