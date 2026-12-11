#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SOURCE="$ROOT/www/icon-512.png"
DEST="$ROOT/native-ios/App/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
test -s "$SOURCE"
sips -z 1024 1024 "$SOURCE" --out "$DEST"
test -s "$DEST"

cp "$SOURCE" "$ROOT/native-ios/App/Assets.xcassets/AboutIcon.imageset/AboutIcon.png"
