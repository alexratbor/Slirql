#!/bin/bash
# Build Slirql.app via SwiftPM and install it to /Applications.
set -euo pipefail

cd "$(dirname "$0")/.."

APP_NAME="Slirql"
BUILD_DIR="build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
DEST="/Applications/$APP_NAME.app"

swift build -c release
BIN_PATH="$(swift build -c release --show-bin-path)/$APP_NAME"

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
cp Resources/Info.plist "$APP_BUNDLE/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

# Stable ad-hoc signature bound to bundle identifier so Accessibility permissions persist across rebuilds.
codesign --force --sign - \
    --requirements '=designated => identifier "com.alexratnikov.slirql"' \
    "$APP_BUNDLE"
codesign -v "$APP_BUNDLE"

echo "Built: $APP_BUNDLE"

pkill -x "$APP_NAME" 2>/dev/null || true
sleep 0.4
rm -rf "$DEST"
cp -R "$APP_BUNDLE" "$DEST"
echo "Installed: $DEST"

if [[ "${1:-}" != "--no-launch" ]]; then
    open "$DEST"
    echo "Launched."
fi
