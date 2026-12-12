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
- Per-app bindings with a global fallback.
- Built-in actions (tabs, windows, Mission Control, media keys, and more), keyboard shortcuts, and opening files, websites, or apps.
- Move / Resize and Auto Scroll modes.
- Warnings when a gesture conflicts with a macOS trackpad setting.
- Launch at login. Korean, English, and Japanese UI.
- Swift 6 strict concurrency. Magic Mouse gestures are not included.

## Requirements

- macOS 26.0 or later
- A built-in trackpad or Magic Trackpad
- Xcode 27.2 or later (source builds)
- XcodeGen (`brew install xcodegen`)

## Install

Download the release ZIP and move `FourGesture.app` to `/Applications`.

If the app is ad-hoc signed, right-click it and choose Open on first launch.

## Permissions

Allow FourGesture in System Settings > Privacy & Security > Accessibility. It is needed to observe clicks, post keyboard and mouse events, and move windows. The app shows the permission state and guides you to the right pane.

## Usage

1. Click the FourGesture icon in the menu bar.
2. Turn gestures on or off from the menu.
3. Open Settings to assign actions to gestures, globally or per app.
4. Turn on character gestures and launch at login in Settings.
5. If a macOS trackpad gesture overlaps one of yours, turn it off in System Settings > Trackpad.

## Build

```bash
xcodegen generate
xcodebuild -project FourGesture.xcodeproj -scheme FourGesture -configuration Debug \
  -derivedDataPath build build
open build/Build/Products/Debug/FourGesture.app
```

Tests:

```bash
swift test --package-path Packages/GestureKit
xcodebuild -project FourGesture.xcodeproj -scheme FourGesture \
  -destination 'platform=macOS' test
```

## Release

Signing and notarization keys are documented in [docs/RELEASE.md](docs/RELEASE.md). Both GitHub workflows use the `MACOS_RUNNER` variable when set; otherwise they use `xcode-27`. Version numbers never contain the digit 4 (`bash Scripts/check-version.sh`).

## Limitations

- Touch input comes from the private MultitouchSupport framework. It may change between macOS releases, and the app cannot be distributed on the App Store.
- macOS system gestures cannot be suppressed. Turn off the ones that overlap.
- AppleScript files that control other apps are not supported.
- The app is not sandboxed; distribution uses Developer ID.
- Automatic updates are not included.
