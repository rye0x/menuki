#!/bin/zsh
# Regenerates the README demo (docs/images/tokki-demo.png, an animated PNG) and the Settings stills
# from Tokki's real views in demo mode. Quit any running Tokki (its panel would sit above the scene).
# It opens windows on screen for about 15 seconds:
# don't touch the Mac while it runs. Needs Screen Recording permission for your terminal.
set -euo pipefail
cd "$(dirname "$0")/../.."
source scripts/toolchain.sh
SDK="$(pick_sdk)"
WORK="$(mktemp -d)"
APP="$WORK/Showcase.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/Logos" "$WORK/frames"
cp Resources/Info.plist "$APP/Contents/Info.plist"
plutil -replace CFBundleExecutable -string Showcase "$APP/Contents/Info.plist"
plutil -replace CFBundleIdentifier -string io.github.rye0x.tokki.showcase "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cp Resources/Logos/*.svg "$APP/Contents/Resources/Logos/"
swiftc -sdk "$SDK" -swift-version 5 -parse-as-library -target "$TARGET" -D TESTING \
  $(app_sources) scripts/showcase/Showcase.swift -o "$APP/Contents/MacOS/Showcase"
swiftc -sdk "$SDK" -O scripts/showcase/MakeAnimation.swift -o "$WORK/make-animation"
# Run the binary directly (not with `open`) so it records under your terminal's Screen Recording permission.
"$APP/Contents/MacOS/Showcase" "$WORK/frames" --demo
"$WORK/make-animation" "$WORK/frames" docs/images/tokki-demo.png 960 docs/images
echo "Updated docs/images/tokki-demo.png and the settings-*.png stills"
