#!/bin/zsh
# Packages build/Tokki.app for a release: build/Tokki.zip and build/Tokki.dmg.
# The disk image opens to Tokki next to an Applications shortcut, so installing is one drag.
# Run ./scripts/build.sh first.
set -euo pipefail
cd "$(dirname "$0")/.."
APP=build/Tokki.app
VOLUME_NAME="Tokki"
[[ -d "$APP" ]] || { echo "Build Tokki first: ./scripts/build.sh" >&2; exit 1; }

ditto -c -k --keepParent "$APP" build/Tokki.zip

STAGING="$(mktemp -d)"
ditto "$APP" "$STAGING/Tokki.app"
ln -s /Applications "$STAGING/Applications"
hdiutil create -volname "$VOLUME_NAME" -srcfolder "$STAGING" -ov -format UDZO -fs HFS+ build/Tokki.dmg >/dev/null
hdiutil verify build/Tokki.dmg >/dev/null

echo "Packaged build/Tokki.zip and build/Tokki.dmg"
