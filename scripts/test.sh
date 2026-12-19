#!/bin/zsh
# Builds the app's sources together with Tests/ into one test runner and runs it.
# Uses Swift Testing directly, so it works with Command Line Tools as well as Xcode.
# Extra arguments go to the runner, e.g. ./scripts/test.sh --filter Pricing
set -euo pipefail
cd "$(dirname "$0")/.."
source scripts/toolchain.sh
SDK="$(pick_sdk)"
testing_paths
mkdir -p build
# The Testing+Foundation helper module isn't needed, and some Command Line Tools installs ship it empty.
swiftc -sdk "$SDK" -swift-version 5 -parse-as-library -target "$TARGET" -D TESTING \
  -Xfrontend -disable-cross-import-overlays \
  -F "$TESTING_FRAMEWORKS" -Xlinker -rpath -Xlinker "$TESTING_FRAMEWORKS" -plugin-path "$TESTING_PLUGINS" \
  $(app_sources) $(find Tests -name '*.swift' | sort) -o build/MenukiTests
# A fixed time zone with daylight saving makes the date tests deterministic on any machine.
TZ=America/New_York build/MenukiTests "$@"
