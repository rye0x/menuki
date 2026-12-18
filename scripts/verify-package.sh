#!/bin/zsh
# Checks build/Tokki.dmg and build/Tokki.zip the way a user gets them: the disk image mounts and shows
# Tokki next to an Applications shortcut, the zip unpacks, and both hold a signed app with the expected version.
# Run ./scripts/build.sh and ./scripts/package.sh first. Exits non-zero on the first problem.
set -euo pipefail
cd "$(dirname "$0")/.."
EXPECTED_VERSION="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"

fail() { echo "✘ $1" >&2; exit 1; }

check_app() {
  local app="$1" where="$2"
  [[ -x "$app/Contents/MacOS/Tokki" ]] || fail "$where: Tokki.app has no executable"
  local version; version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
  [[ "$version" == "$EXPECTED_VERSION" ]] || fail "$where: version $version, expected $EXPECTED_VERSION"
  [[ -f "$app/Contents/Resources/AppIcon.icns" ]] || fail "$where: app icon missing"
  for logo in claude openai; do
    [[ -f "$app/Contents/Resources/Logos/$logo.svg" ]] || fail "$where: $logo logo missing"
  done
  codesign --verify --deep "$app" || fail "$where: signature doesn't verify"
  echo "✔ $where: Tokki $version, signed, with icon and logos"
}

[[ -f build/Tokki.dmg ]] || fail "build/Tokki.dmg not found; run ./scripts/package.sh"
[[ -f build/Tokki.zip ]] || fail "build/Tokki.zip not found; run ./scripts/package.sh"

hdiutil verify build/Tokki.dmg >/dev/null 2>&1 || fail "Tokki.dmg checksum doesn't verify"
MOUNT="$(mktemp -d)"
hdiutil attach build/Tokki.dmg -mountpoint "$MOUNT" -nobrowse -readonly -quiet || fail "Tokki.dmg doesn't mount"
trap 'hdiutil detach "$MOUNT" -quiet || true' EXIT
[[ -L "$MOUNT/Applications" && "$(readlink "$MOUNT/Applications")" == "/Applications" ]] \
  || fail "Tokki.dmg: Applications shortcut missing"
check_app "$MOUNT/Tokki.app" "Tokki.dmg"

UNZIPPED="$(mktemp -d)"
ditto -x -k build/Tokki.zip "$UNZIPPED" || fail "Tokki.zip doesn't unpack"
check_app "$UNZIPPED/Tokki.app" "Tokki.zip"

echo "✔ Packages verified"
