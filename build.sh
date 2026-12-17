#!/bin/zsh
# Builds build/Tokki.app (menu bar only, no Dock icon).
set -euo pipefail
cd "$(dirname "$0")"
APP=build/Tokki.app
mkdir -p "$APP/Contents/MacOS"
swiftc -sdk /Library/Developer/CommandLineTools/SDKs/MacOSX15.5.sdk -O -swift-version 5 -parse-as-library -target arm64-apple-macos14 \
  Sources/*.swift -o "$APP/Contents/MacOS/Tokki"
cp Info.plist "$APP/Contents/Info.plist"
mkdir -p "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"
echo "Built $APP"
