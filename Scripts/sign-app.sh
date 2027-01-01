#!/usr/bin/env bash
set -euo pipefail

APP="$1"
IDENTITY="${2:--}"
TIMESTAMP="${3:---timestamp}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OPTIONS=(--force --sign "$IDENTITY")

if [ "$IDENTITY" != "-" ]; then
  OPTIONS+=(--options runtime "$TIMESTAMP")
fi

for library in "$APP"/Contents/MacOS/*.dylib; do
  [ -e "$library" ] && codesign "${OPTIONS[@]}" "$library"
done
codesign "${OPTIONS[@]}" "$APP/Contents/Helpers/usager-statusline"
if [ -d "$APP/Contents/Resources/VSLightAudioDriver.driver" ]; then
  codesign "${OPTIONS[@]}" "$APP/Contents/Resources/VSLightAudioDriver.driver"
fi
codesign "${OPTIONS[@]}" --entitlements "$ROOT/Sources/BTool.entitlements" "$APP"
codesign --verify --deep --strict --verbose=1 "$APP"
