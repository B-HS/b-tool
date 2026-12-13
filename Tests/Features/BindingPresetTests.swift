import GestureCore
import XCTest
@testable import FourGesture

final class BindingPresetTests: XCTestCase {
    private static let safari = ApplicationIdentity(bundleIdentifier: "com.apple.Safari", displayName: "Safari")
    private static let terminal = ApplicationIdentity(bundleIdentifier: "com.apple.Terminal", displayName: "Terminal")
    private static let shortcut = KeyboardShortcut(keyCode: 0x11, modifiers: [.command], keyLabel: "T")
    private static let paragraphSeparator = "\n\n"

    private static var preset: GestureBindingPreset {
        GestureBindingPreset(
            trackpadBindings: GestureBindingTable(
                global: [
                    .oneFixLeftTap: GestureBinding(.builtIn(.previousTab)),
                    .threeSwipeUp: GestureBinding(.keyboardShortcut(shortcut)),
                ],
                applications: [
                    ApplicationGestureBindings(application: safari, bindings: [
                        .threeFingerTap: GestureBinding(.none),
                        .fourFingerTap: GestureBinding(.openFile(path: "/Users/Shared/Example.scpt"), isEnabled: false),
                    ]),
                ]
            ),
            characterBindings: GestureBindingTable(
                global: [
                    .t: GestureBinding(.launchApplication(terminal)),
                    .w: GestureBinding(.openURL("https://example.com")),
                    .up: GestureBinding(.builtIn(.copy)),
                ],
                applications: [ApplicationGestureBindings(application: terminal, unassignedGestures: UnassignedGesturesEntry())]
            )
        )
    }

    func testExportedPresetReadsBackAsTheSameTables() throws {
        let fileURL = try makeTemporaryDirectory().appending(path: "preset.json")
        try Self.preset.encodedData().write(to: fileURL)

        XCTAssertEqual(try BindingPresetFile.read(from: fileURL), BindingPresetImport(preset: Self.preset, droppedEntryCount: 0))
    }

    func testEntriesThisVersionDoesNotUnderstandAreReported() throws {
        let fileURL = try makeTemporaryDirectory().appending(path: "newer-gestures.json")
        let json = #"""
        {
          "format": "\#(GestureBindingPreset.formatIdentifier)",
          "formatVersion": 1,
          "trackpadBindings": {
            "global": {
              "threeFingerTap": {"action": {"builtIn": {"_0": "middleClick"}}, "isEnabled": true},
              "fiveFingerTap": {"action": {"builtIn": {"_0": "middleClick"}}, "isEnabled": true}
            }
          }
        }
        """#
        try Data(json.utf8).write(to: fileURL)

        let presetImport = try BindingPresetFile.read(from: fileURL)

        XCTAssertEqual(presetImport.droppedEntryCount, 1)
        XCTAssertEqual(presetImport.preset.trackpadBindings.global, [.threeFingerTap: GestureBinding(.builtIn(.middleClick))])
    }

    func testFileAtTheSizeLimitIsRead() throws {
        let fileURL = try makeTemporaryDirectory().appending(path: "padded.json")
        var data = try Self.preset.encodedData()
        data.append(Data(repeating: UInt8(ascii: " "), count: BindingPresetFile.maximumByteCount - data.count))
        try data.write(to: fileURL)

        XCTAssertEqual(try BindingPresetFile.read(from: fileURL).preset, Self.preset)
    }

    func testFilesThatCannotBeImportedAreRejectedWithTheirReason() throws {
        let directory = try makeTemporaryDirectory()
        let settingsFile = directory.appending(path: "settings.json")
        try JSONEncoder().encode(GestureSettings()).write(to: settingsFile)
        let newerFile = directory.appending(path: "newer.json")
        try Data(#"{"format": "\#(GestureBindingPreset.formatIdentifier)", "formatVersion": 99}"#.utf8).write(to: newerFile)
        let largeFile = directory.appending(path: "large.json")
        try Data(repeating: UInt8(ascii: " "), count: BindingPresetFile.maximumByteCount + 1).write(to: largeFile)

        XCTAssertEqual(readFailure(directory.appending(path: "missing.json")), .unreadable)
        XCTAssertEqual(readFailure(directory), .unreadable)
        XCTAssertEqual(readFailure(largeFile), .tooLarge)
        XCTAssertEqual(readFailure(settingsFile), .notAPreset)
        XCTAssertEqual(readFailure(newerFile), .newerFormatVersion)
    }

    func testImportSummaryCountsAssignmentsEntriesAndCustomActions() {
        let presetImport = BindingPresetImport(preset: Self.preset, droppedEntryCount: 2)

        XCTAssertEqual(presetImport.trackpadAssignmentCount, 4)
        XCTAssertEqual(presetImport.characterAssignmentCount, 3)
        XCTAssertEqual(presetImport.applicationEntryCount, 2)
        XCTAssertEqual(presetImport.customActionCount, 4)
        XCTAssertEqual(presetImport.confirmationMessage.components(separatedBy: Self.paragraphSeparator).count, 4)
    }

    func testConfirmationWarnsOnlyWhenSomethingNeedsAttention() {
        let builtInOnly = GestureBindingPreset(trackpadBindings: GestureBindingTable(global: [
            .oneFixLeftTap: GestureBinding(.builtIn(.previousTab)),
            .threeFingerTap: GestureBinding(.none),
        ]))
        let presetImport = BindingPresetImport(preset: builtInOnly, droppedEntryCount: 0)

        XCTAssertEqual(presetImport.customActionCount, 0)
        XCTAssertEqual(presetImport.confirmationMessage.components(separatedBy: Self.paragraphSeparator).count, 2)
    }

    func testOnlyUserDefinedActionsAreCustom() {
        XCTAssertFalse(GestureAction.none.isCustom)
        XCTAssertFalse(GestureAction.builtIn(.quit).isCustom)
        XCTAssertTrue(GestureAction.keyboardShortcut(Self.shortcut).isCustom)
        XCTAssertTrue(GestureAction.launchApplication(Self.terminal).isCustom)
        XCTAssertTrue(GestureAction.openFile(path: "/Users/Shared/Example.scpt").isCustom)
        XCTAssertTrue(GestureAction.openURL("https://example.com").isCustom)
    }

    private func readFailure(_ url: URL) -> BindingPresetFailure? {
        do throws(BindingPresetFailure) {
            _ = try BindingPresetFile.read(from: url)
            return nil
        } catch {
            return error
        }
    }

    private func makeTemporaryDirectory() throws -> URL {
        let directory = URL.temporaryDirectory.appending(path: "BindingPresetTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock {
            try? FileManager.default.removeItem(at: directory)
        }
        return directory
    }
}
