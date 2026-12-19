#!/bin/zsh
# Packages build/Menuki.app for a release: build/Menuki.zip and build/Menuki.dmg.
# The disk image opens to Menuki next to an Applications shortcut, so installing is one drag.
# Run ./scripts/build.sh first.
set -euo pipefail
cd "$(dirname "$0")/.."
APP=build/Menuki.app
VOLUME_NAME="Menuki"
[[ -d "$APP" ]] || { echo "Build Menuki first: ./scripts/build.sh" >&2; exit 1; }

ditto -c -k --keepParent "$APP" build/Menuki.zip

STAGING="$(mktemp -d)"
ditto "$APP" "$STAGING/Menuki.app"
ln -s /Applications "$STAGING/Applications"
hdiutil create -volname "$VOLUME_NAME" -srcfolder "$STAGING" -ov -format UDZO -fs HFS+ build/Menuki.dmg >/dev/null
hdiutil verify build/Menuki.dmg >/dev/null

echo "Packaged build/Menuki.zip and build/Menuki.dmg"
