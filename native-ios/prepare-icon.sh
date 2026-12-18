#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ICON="$ROOT/native-ios/App/AppIcon.icon"
SOURCE="$ROOT/native-ios/Resources/IconSources/AphelionLight.png"
DEST="$ROOT/native-ios/App/Assets.xcassets/AboutIcon.imageset/AboutIcon.png"
test -s "$SOURCE"
test -s "$ICON/icon.json"
test -s "$ICON/Assets/Planet.svg"
test -s "$ICON/Assets/Orbit.svg"

# Clean a generated PNG left by an older local build; it would otherwise
# shadow the selected Icon Composer package with the identical name.
OLD="$ROOT/native-ios/App/Assets.xcassets/AppIcon.appiconset"
rm -f "$OLD/AppIcon.png"
rmdir "$OLD" 2>/dev/null || true
cp "$SOURCE" "$DEST"
