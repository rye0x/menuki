#!/bin/zsh
# Packages build/Menuki.app for a release: build/Menuki-<version>.dmg and .zip, named after the app's version.
# build/Menuki.dmg is a copy of the disk image under its old name: the updater in Menuki 0.6.0 to 0.7.2 and the
# website's Download button look for exactly that. Drop it once neither needs it.
# The disk image opens to Menuki next to an Applications shortcut, so installing is one drag.
# Run ./scripts/build.sh first.
set -euo pipefail
cd "$(dirname "$0")/.."
APP=build/Menuki.app
VOLUME_NAME="Menuki"
[[ -d "$APP" ]] || { echo "Build Menuki first: ./scripts/build.sh" >&2; exit 1; }

VERSION="$(plutil -extract CFBundleShortVersionString raw "$APP/Contents/Info.plist")"
DMG="build/Menuki-$VERSION.dmg"
ZIP="build/Menuki-$VERSION.zip"

ditto -c -k --keepParent "$APP" "$ZIP"

STAGING="$(mktemp -d)"
ditto "$APP" "$STAGING/Menuki.app"
ln -s /Applications "$STAGING/Applications"
hdiutil create -volname "$VOLUME_NAME" -srcfolder "$STAGING" -ov -format UDZO -fs HFS+ "$DMG" >/dev/null
hdiutil verify "$DMG" >/dev/null
cp "$DMG" build/Menuki.dmg

echo "Packaged $DMG, $ZIP and build/Menuki.dmg"
