#!/bin/zsh
# Regenerates Resources/AppIcon.icns from Tools/make-icon.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
WORK=$(mktemp -d)
SET="$WORK/AppIcon.iconset"
mkdir -p "$SET"
swift -sdk /Library/Developer/CommandLineTools/SDKs/MacOSX15.5.sdk Tools/make-icon.swift "$WORK/icon.png"
for size in 16 32 128 256 512; do
  sips -z $size $size "$WORK/icon.png" --out "$SET/icon_${size}x${size}.png" >/dev/null
  sips -z $((size * 2)) $((size * 2)) "$WORK/icon.png" --out "$SET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o Resources/AppIcon.icns
cp "$WORK/icon.png" Resources/icon.png
echo "Wrote Resources/AppIcon.icns"
