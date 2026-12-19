#!/bin/bash
# Builds TaskCal and packages it as build/TaskCal-<version>.dmg.
# Needs Xcode and create-dmg (brew install create-dmg).
# The app is ad-hoc signed, not notarized.
set -euo pipefail
cd "$(dirname "$0")/.."

# xcodebuild needs full Xcode, even if xcode-select points at the Command Line Tools.
if ! xcodebuild -version >/dev/null 2>&1; then
  export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"
fi
command -v create-dmg >/dev/null || { echo "create-dmg not found. Run: brew install create-dmg" >&2; exit 1; }

ARCHIVE=build/TaskCal.xcarchive
STAGE=build/dmg
rm -rf "$ARCHIVE" "$STAGE"
mkdir -p "$STAGE"

echo "Archiving..."
xcodebuild -quiet -project TaskCal.xcodeproj -scheme TaskCal -configuration Release \
  -destination "generic/platform=macOS" -derivedDataPath build/DerivedData \
  -archivePath "$ARCHIVE" archive

APP="$STAGE/TaskCal.app"
ditto "$ARCHIVE/Products/Applications/TaskCal.app" "$APP"
codesign --verify --deep --strict "$APP"

VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")"
DMG="build/TaskCal-$VERSION.dmg"
rm -f "$DMG"

create-dmg --volname "TaskCal" --window-size 600 340 --icon-size 100 \
  --icon "TaskCal.app" 150 150 --app-drop-link 450 150 \
  "$DMG" "$STAGE"

echo "Built $DMG"
