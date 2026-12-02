#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="$(tr -d '[:space:]' < VERSION)"
APP_BUNDLE="$ROOT_DIR/build/Slirql.app"
STAGING_DIR="$ROOT_DIR/build/dmg-staging"
DMG_PATH="$ROOT_DIR/build/Slirql-${VERSION}.dmg"

if [ ! -d "$APP_BUNDLE" ]; then
    echo "Slirql.app not found at $APP_BUNDLE. Running scripts/build.sh..."
    "$ROOT_DIR/scripts/build.sh"
fi

rm -rf "$STAGING_DIR" "$DMG_PATH"
mkdir -p "$STAGING_DIR"

cp -R "$APP_BUNDLE" "$STAGING_DIR/Slirql.app"
ln -s /Applications "$STAGING_DIR/Applications"

hdiutil create \
    -volname "Slirql v${VERSION}" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH"

rm -rf "$STAGING_DIR"
echo "Created DMG: $DMG_PATH"
