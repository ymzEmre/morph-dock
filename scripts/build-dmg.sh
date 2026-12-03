#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DERIVED_DATA="$ROOT_DIR/build/dmg-derived"
PRODUCTS_DIR="$DERIVED_DATA/Build/Products/Release"
DIST_DIR="$ROOT_DIR/dist"
DMG_NAME="MorphDock.dmg"
DMG_PATH="$DIST_DIR/$DMG_NAME"
VOLUME_NAME="Morph Dock"
STAGING_DIR="$(mktemp -d)"

cleanup() {
    rm -rf "$STAGING_DIR"
}
trap cleanup EXIT

echo "Building Release configuration..."
xcodebuild \
    -project "$ROOT_DIR/morph.xcodeproj" \
    -scheme morph \
    -configuration Release \
    -derivedDataPath "$DERIVED_DATA" \
    clean build

APP_PATH="$(find "$PRODUCTS_DIR" -maxdepth 1 -name "*.app" -print -quit)"
if [[ -z "${APP_PATH:-}" || ! -d "$APP_PATH" ]]; then
    echo "Error: Could not find built .app bundle in $PRODUCTS_DIR" >&2
    exit 1
fi

APP_BASENAME="$(basename "$APP_PATH")"
echo "Staging $APP_BASENAME..."
cp -R "$APP_PATH" "$STAGING_DIR/$APP_BASENAME"
ln -s /Applications "$STAGING_DIR/Applications"

mkdir -p "$DIST_DIR"
rm -f "$DMG_PATH"

echo "Creating $DMG_PATH..."
hdiutil create \
    -volname "$VOLUME_NAME" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH"

echo ""
echo "DMG created at: $DMG_PATH"
echo ""
echo "Optional: For public distribution outside your Mac, sign & notarize with Developer ID:"
echo "  codesign --deep --force --options runtime --sign \"Developer ID Application: YOUR NAME (TEAM_ID)\" \"$APP_PATH\""
echo "  xcrun notarytool submit \"$DMG_PATH\" --keychain-profile \"AC_PASSWORD\" --wait"
echo "  xcrun stapler staple \"$DMG_PATH\""
