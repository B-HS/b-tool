import Foundation

/// Why data could not be read as a ``GestureBindingPreset``.
public enum GestureBindingPresetError: Error, Hashable, Sendable {
    /// The data is not a JSON object marked as a FourGesture binding preset.
    case notAPreset
    /// The preset uses a format version newer than ``GestureBindingPreset/currentFormatVersion``.
    case newerFormatVersion
}

/// A shareable set of bindings: the trackpad and character binding tables with their per-application entries,
/// enable checkboxes and "All Unassigned Gestures" entries. Recognition parameters, character recognition
/// options, action options and application preferences are not part of a preset.
///
/// The encoded form carries ``formatIdentifier`` and a format version. Decoding requires both, rejects newer
/// format versions and otherwise drops what this version does not understand like ``GestureSettings``.
public struct GestureBindingPreset: Hashable, Sendable, Codable {
    public static let formatIdentifier = "com.bhs.fourgesture.binding-preset"
    public static let currentFormatVersion = 1

    public var trackpadBindings: GestureBindingTable<TrackpadGesture>
    public var characterBindings: GestureBindingTable<CharacterGesture>

    public init(
        trackpadBindings: GestureBindingTable<TrackpadGesture> = GestureBindingTable(),
        characterBindings: GestureBindingTable<CharacterGesture> = GestureBindingTable()
    ) {
        self.trackpadBindings = trackpadBindings
        self.characterBindings = characterBindings
    }

    fileprivate enum CodingKeys: String, CodingKey {
        case format
        case formatVersion
        case trackpadBindings
        case characterBindings
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard container.decodeLeniently(String.self, forKey: .format) == Self.formatIdentifier,
              let formatVersion = container.decodeLeniently(Int.self, forKey: .formatVersion) else {
            throw GestureBindingPresetError.notAPreset
        }
        guard formatVersion <= Self.currentFormatVersion else {
            throw GestureBindingPresetError.newerFormatVersion
        }
        trackpadBindings = container.decodeLeniently(GestureBindingTable<TrackpadGesture>.self, forKey: .trackpadBindings)
            ?? GestureBindingTable()
        characterBindings = container.decodeLeniently(
            GestureBindingTable<CharacterGesture>.self,
            forKey: .characterBindings
        ) ?? GestureBindingTable()
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(Self.formatIdentifier, forKey: .format)
        try container.encode(Self.currentFormatVersion, forKey: .formatVersion)
        try container.encode(trackpadBindings, forKey: .trackpadBindings)
        try container.encode(characterBindings, forKey: .characterBindings)
    }

    /// Reads an encoded preset. `droppedEntryCount` is the number of bindings and application entries in the
    /// data that were left out because this version did not understand them or they repeat an earlier application.
    public static func decode(
        from data: Data
    ) throws(GestureBindingPresetError) -> (preset: GestureBindingPreset, droppedEntryCount: Int) {
        do {
            let decoder = JSONDecoder()
            let preset = try decoder.decode(Self.self, from: data)
            let encodedEntryCount = try decoder.decode(EncodedPresetEntryCount.self, from: data).value
            return (preset, encodedEntryCount - preset.trackpadBindings.entryCount - preset.characterBindings.entryCount)
        } catch let error as GestureBindingPresetError {
            throw error
        } catch {
            throw .notAPreset
        }
    }

    /// The preset as human-readable JSON with sorted keys, the form written to preset files.
    public func encodedData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }
}

extension GestureSettings {
    /// The binding tables as a preset. Setting it replaces both tables and leaves every other setting alone.
    public var bindingPreset: GestureBindingPreset {
        get {
            GestureBindingPreset(trackpadBindings: trackpadBindings, characterBindings: characterBindings)
        }
        set {
            trackpadBindings = newValue.trackpadBindings
            characterBindings = newValue.characterBindings
        }
    }
}

extension GestureBindingTable {
    fileprivate var entryCount: Int {
        allBindings.count + applications.count
    }
}

private struct EncodedPresetEntryCount: Decodable {
    let value: Int

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: GestureBindingPreset.CodingKeys.self)
        value = [GestureBindingPreset.CodingKeys.trackpadBindings, .characterBindings].reduce(0) { count, key in
            count + (container.decodeLeniently(EncodedTableEntryCount.self, forKey: key)?.value ?? 0)
        }
    }
}

private struct EncodedTableEntryCount: Decodable {
    private enum CodingKeys: String, CodingKey {
        case global
        case applications
    }

    let value: Int

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let applications = container.decodeLeniently([EncodedApplicationEntryCount].self, forKey: .applications) ?? []
        value = container.keyCount(forKey: .global) + applications.reduce(0) { $0 + $1.value }
    }
}

private struct EncodedApplicationEntryCount: Decodable {
    private enum CodingKeys: String, CodingKey {
        case bindings
    }

    let value: Int

    init(from decoder: any Decoder) {
        value = 1 + ((try? decoder.container(keyedBy: CodingKeys.self))?.keyCount(forKey: .bindings) ?? 0)
    }
}
