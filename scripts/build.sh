#!/bin/zsh
# Builds build/Tokki.app (menu bar only, no Dock icon).
set -euo pipefail
cd "$(dirname "$0")/.."
APP=build/Tokki.app
SDK=/Library/Developer/CommandLineTools/SDKs/MacOSX15.5.sdk
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Logos"
swiftc -sdk "$SDK" -O -swift-version 5 -parse-as-library -target arm64-apple-macos14 \
  $(find Sources -name '*.swift' | sort) -o "$APP/Contents/MacOS/Tokki"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Resources/Logos/*.svg "$APP/Contents/Resources/Logos/"
codesign --force --sign - "$APP"
echo "Built $APP"
