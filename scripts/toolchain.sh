#!/bin/zsh
# Shared by build.sh and test.sh: picks an SDK the installed Swift compiler can build against,
# and finds the Swift Testing framework for Command Line Tools or a full Xcode.

TARGET=arm64-apple-macos14
DEVELOPER_DIR="$(xcode-select -p)"

# The default SDK can be newer than the compiler (Command Line Tools ship both separately),
# so fall back to the newest SDK that type-checks a trivial file.
pick_sdk() {
  if [[ -n "${MENUKI_SDK:-}" ]]; then echo "$MENUKI_SDK"; return; fi
  local probe; probe="$(mktemp -d)/probe.swift"
  echo 'import SwiftUI' > "$probe"
  local default_sdk; default_sdk="$(xcrun --show-sdk-path)"
  for sdk in "$default_sdk" $(ls -d "$(dirname "$default_sdk")"/MacOSX[0-9]*.sdk 2>/dev/null | sort -rV); do
    if swiftc -sdk "$sdk" -target "$TARGET" -typecheck "$probe" 2>/dev/null; then echo "$sdk"; return; fi
  done
  echo "No macOS SDK works with this Swift compiler." >&2
  return 1
}

# Swift Testing lives in different places in Command Line Tools and in Xcode.
testing_paths() {
  if [[ -d "$DEVELOPER_DIR/Platforms/MacOSX.platform" ]]; then
    TESTING_FRAMEWORKS="$DEVELOPER_DIR/Platforms/MacOSX.platform/Developer/Library/Frameworks"
    TESTING_PLUGINS="$DEVELOPER_DIR/Toolchains/XcodeDefault.xctoolchain/usr/lib/swift/host/plugins/testing"
  else
    TESTING_FRAMEWORKS="$DEVELOPER_DIR/Library/Developer/Frameworks"
    TESTING_PLUGINS="$DEVELOPER_DIR/usr/lib/swift/host/plugins/testing"
  fi
  [[ -d "$TESTING_FRAMEWORKS/Testing.framework" ]] || { echo "Swift Testing not found in $TESTING_FRAMEWORKS" >&2; return 1; }
}

app_sources() {
  find Sources -name '*.swift' | sort
}
