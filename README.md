<p align="center">
  <img src="Resources/icon.png" width="96" height="96" alt="FourGesture" />
</p>

<h1 align="center">FourGesture</h1>

<p align="center">A macOS 26 menu bar app that brings Jitouch-style trackpad gestures back.</p>

<p align="center">
  <a href="https://github.com/B-HS/four-gesture/releases/latest"><b>Download the latest release</b></a>
</p>

## Features

- Trackpad gestures: One-Fix and Two-Fix combinations, three- and four-finger taps, clicks, swipes and pinches, Pinky-To-Index sequences, and left/right side scroll.
- Character gestures drawn with one or two fingers.
- Per-app bindings with a global fallback. No gesture is bound until you assign it.
- Export and import binding presets as JSON files.
- Built-in actions (tabs, windows, Mission Control, media keys, and more), keyboard shortcuts, and opening files, websites, or apps.
- Move / Resize and Auto Scroll modes.
- Warnings when a gesture conflicts with a macOS trackpad setting.
- Launch at login. Korean, English, and Japanese UI.
- Swift 6 strict concurrency. Magic Mouse gestures are not included.

## Requirements

- macOS 26.0 or later
- Apple Silicon Mac (release builds are arm64 only)
- A built-in trackpad or Magic Trackpad
- Xcode 27.2 or later (source builds)
- XcodeGen (`brew install xcodegen`)

## Install

Download the release ZIP and move `FourGesture.app` to `/Applications`.

If the app is ad-hoc signed, macOS blocks the first launch. Open System Settings > Privacy & Security and click Open Anyway for FourGesture.

## Permissions

Allow FourGesture in System Settings > Privacy & Security > Accessibility. It is needed to observe clicks, post keyboard and mouse events, and move windows. Without the permission, FourGesture opens its settings window at launch with a button that requests it.

Quit FourGesture before turning the permission off. Ad-hoc signed builds get a new code signature with every update, so macOS may stop trusting the old Accessibility entry. If Settings shows the permission as not allowed after an update, remove FourGesture from the Accessibility list and add it again.

If the General tab never shows touch input while you use the trackpad, check System Settings > Privacy & Security > Input Monitoring.

## Usage

1. Click the FourGesture icon in the menu bar and choose Turn FourGesture On or Off, or Settings…
2. Settings > General: permission, trackpad status (fingers touching now), Open at Login, overlapping system gestures.
3. Settings > Gestures: a new install has no bindings. Assign an action to each gesture you want, for all apps or one app.
4. Settings > Characters: character gestures are off until you turn on Enable Character Gestures, and drawn characters need their own actions.
5. Export Preset… and Import Preset… (Gestures and Characters tabs) save or load all trackpad and character bindings as one JSON file. Importing replaces your current bindings after a confirmation that shows what the preset contains and warns about keyboard shortcut, app, file, and website actions. Clear All… removes the bindings of the current tab.
6. Settings > Recognition: sensitivity, tap time, and Index–Ring Distance.
7. If a macOS trackpad gesture overlaps one of yours, turn it off in System Settings > Trackpad.

## Build

```bash
./start.sh
```

`start.sh` builds the app, quits the running copy, and opens the new build. It signs with a Developer ID or Apple Development certificate from your keychain when one exists, so the Accessibility permission survives rebuilds; otherwise it signs ad hoc. See `./start.sh --help` for options.

Tests:

```bash
swift test --package-path Packages/GestureKit
xcodebuild -project FourGesture.xcodeproj -scheme FourGesture \
  -destination 'platform=macOS' test
```

## Release

Signing and notarization keys are documented in [docs/RELEASE.md](docs/RELEASE.md). Both GitHub workflows use the `MACOS_RUNNER` variable when set; otherwise they use `xcode-27`. Version numbers never contain the digit 4 (`bash Scripts/check-version.sh`).

## Limitations

- Gestures have been tested only with synthetic touch frames. Coordinate direction, touch states, and timing and distance thresholds are not yet verified or tuned on a real trackpad.
- Touch input comes from the private MultitouchSupport framework. It may change between macOS releases, and the app cannot be distributed on the App Store.
- macOS system gestures cannot be suppressed. Turn off the ones that overlap.
- AppleScript files that control other apps are not supported.
- The app is not sandboxed; distribution uses Developer ID.
- Automatic updates are not included.
