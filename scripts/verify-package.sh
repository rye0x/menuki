#!/bin/zsh
# Checks build/Menuki.dmg and build/Menuki.zip the way a user gets them: the disk image mounts and shows
# Menuki next to an Applications shortcut, the zip unpacks, and both hold a signed app with the expected version.
# Run ./scripts/build.sh and ./scripts/package.sh first. Exits non-zero on the first problem.
set -euo pipefail
cd "$(dirname "$0")/.."
EXPECTED_VERSION="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"

fail() { echo "✘ $1" >&2; exit 1; }

check_app() {
  local app="$1" where="$2"
  [[ -x "$app/Contents/MacOS/Menuki" ]] || fail "$where: Menuki.app has no executable"
  local version; version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
  [[ "$version" == "$EXPECTED_VERSION" ]] || fail "$where: version $version, expected $EXPECTED_VERSION"
  [[ -f "$app/Contents/Resources/AppIcon.icns" ]] || fail "$where: app icon missing"
  for logo in claude openai; do
    [[ -f "$app/Contents/Resources/Logos/$logo.svg" ]] || fail "$where: $logo logo missing"
  done
  for sound in Menuki Thock Crisp Woodblock; do
    [[ -f "$app/Contents/Resources/Sounds/$sound.wav" ]] || fail "$where: $sound sound missing"
  done
  codesign --verify --deep "$app" || fail "$where: signature doesn't verify"
  echo "✔ $where: Menuki $version, signed, with icon, logos and sounds"
}

[[ -f build/Menuki.dmg ]] || fail "build/Menuki.dmg not found; run ./scripts/package.sh"
[[ -f build/Menuki.zip ]] || fail "build/Menuki.zip not found; run ./scripts/package.sh"

hdiutil verify build/Menuki.dmg >/dev/null 2>&1 || fail "Menuki.dmg checksum doesn't verify"
MOUNT="$(mktemp -d)"
hdiutil attach build/Menuki.dmg -mountpoint "$MOUNT" -nobrowse -readonly -quiet || fail "Menuki.dmg doesn't mount"
trap 'hdiutil detach "$MOUNT" -quiet || true' EXIT
[[ -L "$MOUNT/Applications" && "$(readlink "$MOUNT/Applications")" == "/Applications" ]] \
  || fail "Menuki.dmg: Applications shortcut missing"
check_app "$MOUNT/Menuki.app" "Menuki.dmg"

UNZIPPED="$(mktemp -d)"
ditto -x -k build/Menuki.zip "$UNZIPPED" || fail "Menuki.zip doesn't unpack"
check_app "$UNZIPPED/Menuki.app" "Menuki.zip"

echo "✔ Packages verified"
