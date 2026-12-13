import XCTest
@testable import GestureCore

final class GestureSettingsTests: XCTestCase {
    func testNewSettingsHaveNoBindings() {
        for settings in [GestureSettings(), GestureSettings.defaults] {
            XCTAssertEqual(settings.trackpadBindings, GestureBindingTable())
            XCTAssertEqual(settings.characterBindings, GestureBindingTable())
        }
    }

    func testEmptyDocumentDecodesToDefaults() throws {
        let decoded = try JSONDecoder().decode(GestureSettings.self, from: Data("{}".utf8))
        XCTAssertEqual(decoded, GestureSettings.defaults)
    }

    func testDocumentWithoutBindingFieldsDecodesToEmptyTables() throws {
        let json = #"{"schemaVersion": 1, "isEnabled": true, "recognition": {"tapDuration": 0.3}}"#
        let decoded = try JSONDecoder().decode(GestureSettings.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.trackpadBindings, GestureBindingTable())
        XCTAssertEqual(decoded.characterBindings, GestureBindingTable())
        XCTAssertEqual(decoded.recognition.tapDuration, 0.3)
    }

    func testStoredBindingsAreReadAsSaved() throws {
        let json = #"""
        {
          "trackpadBindings": {
            "applications": [],
            "global": {
              "oneFixLeftTap": {"action": {"builtIn": {"_0": "previousTab"}}, "isEnabled": true},
              "threeFingerTap": {"action": {"builtIn": {"_0": "middleClick"}}, "isEnabled": false}
            }
          },
          "characterBindings": {
            "applications": [],
            "global": {"slashDown": {"action": {"builtIn": {"_0": "unmaximize"}}, "isEnabled": true}}
          }
        }
        """#
        let decoded = try JSONDecoder().decode(GestureSettings.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.trackpadBindings.global, [
            .oneFixLeftTap: GestureBinding(.builtIn(.previousTab)),
            .threeFingerTap: GestureBinding(.builtIn(.middleClick), isEnabled: false),
        ])
        XCTAssertEqual(decoded.characterBindings.global, [.slashDown: GestureBinding(.builtIn(.unmaximize))])
    }

    func testRoundTripPreservesEveryActionShape() throws {
        var settings = GestureSettings.defaults
        settings.recognition = RecognitionParameters(tapDuration: 0.3, sensitivity: 6, handedness: .left)
        settings.characterRecognition.isEnabled = true
        settings.preferences.logLevel = .debug
        settings.trackpadBindings.global[.fourSwipeUp] = GestureBinding(
            .keyboardShortcut(KeyboardShortcut(keyCode: 0x11, modifiers: [.command, .shift], keyLabel: "T"))
        )
        settings.trackpadBindings.global[.threeSwipeDown] = GestureBinding(.openURL("https://example.com"))
        settings.trackpadBindings.applications = [
            ApplicationGestureBindings(
                application: ApplicationIdentity(bundleIdentifier: "com.apple.Safari", displayName: "Safari"),
                bindings: [
                    .threeFingerTap: GestureBinding(.launchApplication(
                        ApplicationIdentity(bundleIdentifier: "com.apple.Terminal", displayName: "Terminal")
                    )),
                    .fourFingerTap: GestureBinding(.openFile(path: "/Applications"), isEnabled: false),
                ],
                unassignedGestures: UnassignedGesturesEntry()
            ),
        ]
        let data = try JSONEncoder().encode(settings)
        XCTAssertEqual(try JSONDecoder().decode(GestureSettings.self, from: data), settings)
        let json = try XCTUnwrap(String(data: data, encoding: .utf8))
        XCTAssertTrue(json.contains("\"threeFingerTap\""))
    }

    func testActionEncodingMatchesDocumentedShape() throws {
        let builtIn = try JSONEncoder().encode(GestureAction.builtIn(.middleClick))
        XCTAssertEqual(String(data: builtIn, encoding: .utf8), #"{"builtIn":{"_0":"middleClick"}}"#)
        let none = try JSONEncoder().encode(GestureAction.none)
        XCTAssertEqual(String(data: none, encoding: .utf8), #"{"none":{}}"#)
    }

    func testDecodingDropsWhatThisVersionDoesNotUnderstand() throws {
        let json = #"""
        {
          "isEnabled": false,
          "preferences": {"logLevel": "verbose", "showsMenuBarIcon": false},
          "recognition": "fast",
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
                "bindings": {"threeFingerTap": {"action": {"none": {}}, "isEnabled": true}}
              },
              {"bindings": {}}
            ]
          }
        }
        """#
        let decoded = try JSONDecoder().decode(GestureSettings.self, from: Data(json.utf8))
        XCTAssertFalse(decoded.isEnabled)
        XCTAssertFalse(decoded.preferences.showsMenuBarIcon)
        XCTAssertEqual(decoded.preferences.logLevel, AppPreferences.defaults.logLevel)
        XCTAssertEqual(decoded.recognition, .defaults)
        XCTAssertEqual(decoded.trackpadBindings.global, [.threeFingerTap: GestureBinding(.builtIn(.middleClick))])
        XCTAssertEqual(decoded.trackpadBindings.applications.map(\.id), ["com.apple.Safari"])
        XCTAssertEqual(decoded.trackpadBindings.applications.first?.bindings, [.threeFingerTap: GestureBinding(.none)])
        XCTAssertEqual(decoded.characterBindings, GestureBindingTable())
        XCTAssertThrowsError(try JSONDecoder().decode(GestureSettings.self, from: Data("[]".utf8)))
    }

    func testRepeatedApplicationEntriesKeepOnlyTheFirst() throws {
        let json = #"""
        {
          "characterBindings": {
            "applications": [
              {
                "application": {"bundleIdentifier": "com.apple.Safari", "displayName": "Safari"},
                "bindings": {"b": {"action": {"none": {}}, "isEnabled": true}}
              },
              {
                "application": {"bundleIdentifier": "com.apple.finder", "displayName": "Finder"},
                "unassignedGestures": {"isEnabled": true}
              },
              {
                "application": {"bundleIdentifier": "com.apple.Safari", "displayName": "Safari Copy"},
                "bindings": {"f": {"action": {"builtIn": {"_0": "launchFinder"}}, "isEnabled": true}}
              }
            ]
          }
        }
        """#
        let decoded = try JSONDecoder().decode(GestureSettings.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.characterBindings.applications, [
            ApplicationGestureBindings(
                application: ApplicationIdentity(bundleIdentifier: "com.apple.Safari", displayName: "Safari"),
                bindings: [.b: GestureBinding(.none)]
            ),
            ApplicationGestureBindings(
                application: ApplicationIdentity(bundleIdentifier: "com.apple.finder", displayName: "Finder"),
                unassignedGestures: UnassignedGesturesEntry()
            ),
        ])
    }

    func testRecognitionParametersAreClamped() throws {
        let parameters = RecognitionParameters(tapDuration: 2, sensitivity: 1, indexRingDistance: 0.9)
        XCTAssertEqual(parameters.tapDuration, RecognitionParameters.tapDurationRange.upperBound)
        XCTAssertEqual(parameters.sensitivity, RecognitionParameters.sensitivityRange.lowerBound)
        XCTAssertEqual(parameters.indexRingDistance, RecognitionParameters.indexRingDistanceRange.upperBound)
        let decoded = try JSONDecoder().decode(
            RecognitionParameters.self,
            from: Data(#"{"tapDuration":0.01}"#.utf8)
        )
        XCTAssertEqual(decoded.tapDuration, RecognitionParameters.tapDurationRange.lowerBound)
        XCTAssertEqual(decoded.sensitivity, RecognitionParameters.defaultSensitivity)
    }

    func testModeGesturesOnlyAcceptTheirModeAction() {
        let slide = GestureID.trackpad(.oneFixOneSlide)
        XCTAssertTrue(GestureAction.builtIn(.moveResize).isAllowed(for: slide))
        XCTAssertTrue(GestureAction.none.isAllowed(for: slide))
        XCTAssertFalse(GestureAction.builtIn(.zoom).isAllowed(for: slide))
        XCTAssertFalse(GestureAction.builtIn(.autoScroll).isAllowed(for: slide))
        XCTAssertFalse(GestureAction.builtIn(.moveResize).isAllowed(for: .trackpad(.threeFingerTap)))
        XCTAssertFalse(GestureAction.builtIn(.autoScroll).isAllowed(for: .character(.a)))
        XCTAssertTrue(GestureAction.builtIn(.autoScroll).isAllowed(for: .trackpad(.rightSideScroll)))
    }
}
