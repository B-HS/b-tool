<p align="center">
  <img src="docs/assets/icon.png" width="96" height="96" alt="b-tool" />
</p>

<h1 align="center">b-tool</h1>

<p align="center">The macOS tools I use every day, in one menu bar app.</p>

<p align="center">
  <a href="https://github.com/B-HS/b-tool/releases/latest"><b>Download the latest release</b></a>
</p>

<p align="center">
  <img src="docs/assets/settings.png" width="640" alt="b-tool settings" />
</p>

## Tools

| Tool | What it does | Came from |
| --- | --- | --- |
| Sound | Volume to the decimal, presets with shortcuts, output device, per-app volume | vslight |
| Trackpad Gestures | Jitouch-style gestures and drawn characters, per app, with presets | four-gesture |
| Window Switcher | Windows with live previews on a shortcut, across Spaces | indou |
| Window Layout | Halves, corners, maximize, resize, center, restore and move between displays, by shortcut or gesture | new |
| Cursor Finder | Dims everything but the cursor while a shortcut is held | whereismycursor |
| AI Usage | Claude, Codex, Ollama Cloud and OpenCode Go usage next to the Dock | usager |
| Screen Rotation | Rotates built-in and external displays, and reverts unless confirmed | rotator |
| Screen Lock | Locks the screen while the Mac keeps working | on-going-lock |
| Window Corners | Square or rounder corners for the windows of all apps (macOS 26.4+) | new |

Each tool can be turned off on its own. Shortcuts of all tools are checked against each other, and everything but an emergency unlock you choose yourself pauses while the screen is locked. Korean, English and Japanese UI.

## Install

Requires macOS 26.0 or later on Apple Silicon.

1. Download the release ZIP and move `b-tool.app` to `/Applications`.
2. Open it and allow it in System Settings > Privacy & Security > Accessibility.
3. If you used the separate apps, quit them from the notice in the panel and remove them from Login Items. Their settings are copied on the first launch; the screen lock password has to be set again.

| Permission | Used for |
| --- | --- |
| Accessibility | Gestures, window switcher, window layout, exact Dock position |
| Screen Recording | Window previews in the switcher |
| Microphone | Per-app volume, to read the virtual audio device |

## Build

```bash
brew install xcodegen
./start.sh
```

`start.sh` builds the audio driver and the app, signs with a certificate from your keychain when there is one, and opens the new build. See `./start.sh --help`.

```bash
swift test --package-path Packages/GestureKit
swift test --package-path Packages/ToolCores
swift run --package-path Packages/ToolCores UsageSelfTest
xcodebuild -project BTool.xcodeproj -scheme BTool -destination 'platform=macOS' test
python3 Scripts/check-strings.py
```

## Release

Run the Release workflow. It tests, signs, notarizes and creates a draft release. Keys are described in [docs/RELEASE.md](docs/RELEASE.md). Version numbers never contain the digit 4.

## Limitations

- Gestures, the switcher, screen rotation and window corners rely on private macOS APIs or undocumented settings and may break with a macOS update. The app cannot be distributed on the App Store.
- Per-app volume needs the bundled audio driver and an administrator password.
- The screen lock is not a replacement for the macOS lock screen.
- Automatic updates are not included.

## License

[MIT](LICENSE). The audio driver uses [libASPL](https://github.com/gavv/libASPL) (MIT). Pretendard and JetBrains Mono are under the SIL Open Font License 1.1. Their licenses are inside the app.

Design follows [Sharpening](https://github.com/B-HS/Sharpening). Structure and decisions are in [docs/memory/b-tool-architecture.md](docs/memory/b-tool-architecture.md) (Korean).
