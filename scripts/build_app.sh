#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

CONFIGURATION="${1:-release}"

echo "Building Slot ($CONFIGURATION)..."
swift build -c "$CONFIGURATION"

BIN_DIR="$(swift build -c "$CONFIGURATION" --show-bin-path)"
APP="build/Slot.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$BIN_DIR/Slot" "$APP/Contents/MacOS/Slot"
cp "Resources/Info.plist" "$APP/Contents/Info.plist"

if [ ! -f "Resources/AppIcon.icns" ]; then
    echo "Generating app icon..."
    swift scripts/make_icon.swift
    iconutil -c icns "Resources/AppIcon.iconset" -o "Resources/AppIcon.icns"
    rm -rf "Resources/AppIcon.iconset"
fi

cp "Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"

KEYCHAIN="$(pwd)/.signing/slot.keychain-db"
if [ -f "$KEYCHAIN" ]; then
    security unlock-keychain -p slot-local "$KEYCHAIN" >/dev/null
    codesign --force --deep --keychain "$KEYCHAIN" --sign "Slot Local Signing" "$APP" >/dev/null
else
    codesign --force --deep --sign - "$APP" >/dev/null
fi
echo "Built: $(pwd)/$APP"
