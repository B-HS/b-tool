import XCTest
@testable import GestureCore

final class GestureBindingPresetTests: XCTestCase {
    private static let safari = ApplicationIdentity(bundleIdentifier: "com.apple.Safari", displayName: "Safari")
    private static let terminal = ApplicationIdentity(bundleIdentifier: "com.apple.Terminal", displayName: "Terminal")
    private static let scriptPath = "/Users/Shared/Scripts/Tidy Windows.scpt"

    private static var sample: GestureBindingPreset {
        GestureBindingPreset(
            trackpadBindings: GestureBindingTable(
                global: [
                    .oneFixLeftTap: GestureBinding(.builtIn(.previousTab)),
                    .oneFixOneSlide: GestureBinding(.builtIn(.moveResize), isEnabled: false),
                    .fourSwipeUp: GestureBinding(.keyboardShortcut(KeyboardShortcut(keyCode: 0x11, modifiers: [.command], keyLabel: "T"))),
                ],
                applications: [
                    ApplicationGestureBindings(
                        application: safari,
                        bindings: [
                            .threeFingerTap: GestureBinding(.launchApplication(terminal)),
                            .fourFingerTap: GestureBinding(.openFile(path: scriptPath)),
                            .threeSwipeDown: GestureBinding(.none),
                        ],
                        unassignedGestures: UnassignedGesturesEntry(isEnabled: false)
                    ),
                ]
            ),
            characterBindings: GestureBindingTable(
                global: [.w: GestureBinding(.openURL("https://example.com/a/b"))],
                applications: [ApplicationGestureBindings(application: terminal, unassignedGestures: UnassignedGesturesEntry())]
            )
        )
    }

    func testRoundTripRestoresTheSameTables() throws {
        let decoded = try GestureBindingPreset.decode(from: Self.sample.encodedData())

        XCTAssertEqual(decoded.preset, Self.sample)
        XCTAssertEqual(decoded.droppedEntryCount, 0)
    }

    func testEncodedPresetIsIndentedJSONWithSortedKeys() throws {
        let json = try XCTUnwrap(String(data: Self.sample.encodedData(), encoding: .utf8))

        XCTAssertTrue(json.hasPrefix("{\n  \"characterBindings\" : {"), json)
        XCTAssertTrue(json.contains("\"format\" : \"\(GestureBindingPreset.formatIdentifier)\",\n  \"formatVersion\" : 1,\n  \"trackpadBindings\" : {"))
        XCTAssertTrue(json.contains(Self.scriptPath))
    }

    func testEntriesThisVersionDoesNotUnderstandAreDroppedAndCounted() throws {
        let json = #"""
        {
          "format": "com.bhs.fourgesture.binding-preset",
          "formatVersion": 1,
          "trackpadBindings": {
            "global": {
              "threeFingerTap": {"action": {"builtIn": {"_0": "middleClick"}}, "isEnabled": true},
              "fiveFingerTap": {"action": {"builtIn": {"_0": "zoom"}}, "isEnabled": true},
              "fourFingerTap": {"action": {"builtIn": {"_0": "dashboard"}}, "isEnabled": true},
              "fourSwipeUp": {"action": {"runShellCommand": {"_0": "ls"}}, "isEnabled": true}
            },
            "applications": [
              {
                "application": {"bundleIdentifier": "com.apple.Safari", "displayName": "Safari"},
                "bindings": {
                  "threeFingerTap": {"action": {"none": {}}, "isEnabled": true},
                  "sixFingerTap": {"action": {"none": {}}, "isEnabled": true}
                }
              },
              {"bindings": {"threeFingerTap": {"action": {"none": {}}, "isEnabled": true}, "fourFingerTap": {}}},
              null
            ]
          },
          "characterBindings": {
            "global": {
              "up": {"action": {"builtIn": {"_0": "copy"}}, "isEnabled": true},
              "i": {"action": {"builtIn": {"_0": "copy"}}, "isEnabled": true}
            }
          },
          "recognition": {"tapDuration": 0.1}
        }
        """#

        let decoded = try GestureBindingPreset.decode(from: Data(json.utf8))

        XCTAssertEqual(decoded.droppedEntryCount, 9)
        XCTAssertEqual(decoded.preset, GestureBindingPreset(
            trackpadBindings: GestureBindingTable(
                global: [.threeFingerTap: GestureBinding(.builtIn(.middleClick))],
                applications: [ApplicationGestureBindings(application: Self.safari, bindings: [.threeFingerTap: GestureBinding(.none)])]
            ),
            characterBindings: GestureBindingTable(global: [.up: GestureBinding(.builtIn(.copy))])
        ))
    }

    func testRepeatedApplicationEntryIsDroppedAndCounted() throws {
        let json = #"""
        {
          "format": "com.bhs.fourgesture.binding-preset",
          "formatVersion": 1,
          "trackpadBindings": {
            "applications": [
              {
                "application": {"bundleIdentifier": "com.apple.Safari", "displayName": "Safari"},
                "bindings": {"threeFingerTap": {"action": {"none": {}}, "isEnabled": true}}
              },
              {
                "application": {"bundleIdentifier": "com.apple.Safari", "displayName": "Safari"},
                "bindings": {
                  "fourFingerTap": {"action": {"openFile": {"path": "/Users/Shared/Example.scpt"}}, "isEnabled": true},
                  "threeSwipeUp": {"action": {"none": {}}, "isEnabled": true}
                }
              }
            ]
          }
        }
        """#

        let decoded = try GestureBindingPreset.decode(from: Data(json.utf8))

        XCTAssertEqual(decoded.droppedEntryCount, 3)
        XCTAssertEqual(decoded.preset.trackpadBindings.applications, [
            ApplicationGestureBindings(application: Self.safari, bindings: [.threeFingerTap: GestureBinding(.none)]),
        ])
    }

    func testDataThatIsNotAPresetIsRejected() throws {
        let settings = try XCTUnwrap(String(data: JSONEncoder().encode(GestureSettings()), encoding: .utf8))
        let documents = [
            "not json",
            "[]",
            "{}",
            settings,
            #"{"format": "com.example.other", "formatVersion": 1, "trackpadBindings": {}}"#,
            #"{"format": "com.bhs.fourgesture.binding-preset"}"#,
            #"{"format": "com.bhs.fourgesture.binding-preset", "formatVersion": "1"}"#,
        ]

        for document in documents {
            XCTAssertThrowsError(try GestureBindingPreset.decode(from: Data(document.utf8)), document) { error in
                XCTAssertEqual(error as? GestureBindingPresetError, .notAPreset, document)
            }
        }
    }

    func testNewerFormatVersionIsRejectedAndMissingTablesAreEmpty() throws {
        let newer = #"{"format": "com.bhs.fourgesture.binding-preset", "formatVersion": 2}"#
        XCTAssertThrowsError(try GestureBindingPreset.decode(from: Data(newer.utf8))) { error in
            XCTAssertEqual(error as? GestureBindingPresetError, .newerFormatVersion)
        }

        let empty = #"{"format": "com.bhs.fourgesture.binding-preset", "formatVersion": 1}"#
        let decoded = try GestureBindingPreset.decode(from: Data(empty.utf8))
        XCTAssertEqual(decoded.preset, GestureBindingPreset())
        XCTAssertEqual(decoded.droppedEntryCount, 0)
    }

    func testSettingTheBindingPresetReplacesOnlyTheBindingTables() {
        var original = GestureSettings(
            isEnabled: false,
            recognition: RecognitionParameters(tapDuration: 0.3, sensitivity: 6, handedness: .left),
            characterRecognition: CharacterRecognitionSettings(isEnabled: true, isOneFingerDrawingEnabled: true),
            actionOptions: ActionOptions(scrollToEdgeMethod: .commandArrow),
            preferences: AppPreferences(showsMenuBarIcon: false, logLevel: .debug, launchAtLogin: true)
        )
        original.trackpadBindings.global[.threeFingerTap] = GestureBinding(.builtIn(.middleClick))
        original.characterBindings.global[.b] = GestureBinding(.builtIn(.launchBrowser))
        var settings = original

        settings.bindingPreset = Self.sample

        XCTAssertEqual(settings.bindingPreset, Self.sample)
        XCTAssertEqual(settings.trackpadBindings, Self.sample.trackpadBindings)
        XCTAssertEqual(settings.characterBindings, Self.sample.characterBindings)
        settings.bindingPreset = original.bindingPreset
        XCTAssertEqual(settings, original)
    }
}
