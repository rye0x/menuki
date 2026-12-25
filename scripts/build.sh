#!/bin/zsh
# Builds build/Menuki.app (menu bar only, no Dock icon).
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/toolchain.sh
APP=build/Menuki.app
SDK="$(pick_sdk)"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Logos" "$APP/Contents/Resources/Sounds" "$APP/Contents/Resources/Holidays"
swiftc -sdk "$SDK" -O -swift-version 5 -parse-as-library -target "$TARGET" \
  $(app_sources) -o "$APP/Contents/MacOS/Menuki"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Resources/Logos/*.svg "$APP/Contents/Resources/Logos/"
cp Resources/Sounds/*.wav "$APP/Contents/Resources/Sounds/"
cp Resources/Holidays/*.{png,wav} "$APP/Contents/Resources/Holidays/"
codesign --force --sign - "$APP"
echo "Built $APP"
