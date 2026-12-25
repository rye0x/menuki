#!/bin/zsh
# Checks build/Menuki-<version>.dmg and .zip the way a user gets them: the disk image mounts and shows
# Menuki next to an Applications shortcut, the zip unpacks, and both hold a signed app with the expected version.
# Run ./scripts/build.sh and ./scripts/package.sh first. Exits non-zero on the first problem.
set -euo pipefail
cd "$(dirname "$0")/.."
EXPECTED_VERSION="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
DMG="Menuki-$EXPECTED_VERSION.dmg"
ZIP="Menuki-$EXPECTED_VERSION.zip"

fail() { echo "✘ $1" >&2; exit 1; }

check_app() {
  local app="$1" where="$2"
  [[ -x "$app/Contents/MacOS/Menuki" ]] || fail "$where: Menuki.app has no executable"
  local version; version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
  [[ "$version" == "$EXPECTED_VERSION" ]] || fail "$where: version $version, expected $EXPECTED_VERSION"
  [[ -f "$app/Contents/Resources/AppIcon.icns" ]] || fail "$where: app icon missing"
  for logo in claude openai cursor gemini; do
    [[ -f "$app/Contents/Resources/Logos/$logo.svg" ]] || fail "$where: $logo logo missing"
  done
  for sound in Menuki Thock Crisp Woodblock; do
    [[ -f "$app/Contents/Resources/Sounds/$sound.wav" ]] || fail "$where: $sound sound missing"
  done
  for file in bunny-christmas.png bunny-new-year.png gift-box.png gift-lid.png gift.wav; do
    [[ -f "$app/Contents/Resources/Holidays/$file" ]] || fail "$where: Holidays/$file missing"
  done
  codesign --verify --deep "$app" || fail "$where: signature doesn't verify"
  echo "✔ $where: Menuki $version, signed, with icon, logos, sounds and the holiday gift"
}

[[ -f "build/$DMG" ]] || fail "build/$DMG not found; run ./scripts/package.sh"
[[ -f "build/$ZIP" ]] || fail "build/$ZIP not found; run ./scripts/package.sh"
cmp -s "build/$DMG" build/Menuki.dmg || fail "Menuki.dmg isn't a copy of $DMG; the updater and website need it"

hdiutil verify "build/$DMG" >/dev/null 2>&1 || fail "$DMG checksum doesn't verify"
MOUNT="$(mktemp -d)"
hdiutil attach "build/$DMG" -mountpoint "$MOUNT" -nobrowse -readonly -quiet || fail "$DMG doesn't mount"
trap 'hdiutil detach "$MOUNT" -quiet || true' EXIT
[[ -L "$MOUNT/Applications" && "$(readlink "$MOUNT/Applications")" == "/Applications" ]] \
  || fail "$DMG: Applications shortcut missing"
check_app "$MOUNT/Menuki.app" "$DMG"

UNZIPPED="$(mktemp -d)"
ditto -x -k "build/$ZIP" "$UNZIPPED" || fail "$ZIP doesn't unpack"
check_app "$UNZIPPED/Menuki.app" "$ZIP"

echo "✔ Packages verified"
