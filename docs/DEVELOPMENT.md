# Developing Menuki

Everything you need to build, test and change Menuki. For using it, see the [README](../README.md).

## Requirements

- macOS 14 or later on an Apple Silicon Mac
- The Xcode Command Line Tools (`xcode-select --install`). A full Xcode also works.

No SwiftPM and no third-party dependencies: the scripts call `swiftc` directly.

## Build and run

```sh
git clone https://github.com/rye0x/menuki.git
cd menuki
./scripts/build.sh                      # builds build/Menuki.app
open -n build/Menuki.app --args --demo   # sample data, no Keychain, no network
```

Demo mode shows three sample accounts (two Claude, one ChatGPT) and never reads logins or sends requests, so it can run next to an installed copy. Add `-menuBarStyle <name>` to start in a style, for example `-menuBarStyle rings`, or `--holiday christmas` or `--holiday new-year` to see that gift on any day. Without `-n`, `open` brings an already running Menuki to the front and ignores the arguments.

Keep your daily copy in `/Applications` and develop with the demo, so two real copies never query your accounts at once.

## Tests

```sh
./scripts/test.sh                    # every test
./scripts/test.sh --filter Pricing   # one suite
```

Tests use [Swift Testing](https://developer.apple.com/documentation/testing) and live in `Tests/`, one file per area, with shared fixtures in `Tests/Support/`. `scripts/test.sh` compiles the app's sources and the tests into one runner and runs it with `TZ=America/New_York`, so date tests cover a daylight saving change on any machine.

Rules the suite follows:

- **Expected values come from outside the code under test**: prices from Anthropic's pricing page, wire formats from the Codex CLI's own models, a Keychain name from `shasum`.
- **Edge cases and failure paths**, not just the happy path: corrupt files, missing logins, expired tokens, repeated events, unknown models, boundaries.
- **Never weaken a test to make it pass.** Fix the code, or explain which rule changed.
- **No test touches your real settings or logins**: they use temporary folders and private preferences.

## CI and releases

- **`.github/workflows/ci.yml`** runs on every pull request and every push to `main`: the tests, the build, the DMG and zip packaging, and `scripts/verify-package.sh`, which mounts the DMG and unpacks the zip to check the app inside (version, signature, icon, logos, sounds). The DMG is kept for 7 days as a download on the run's page, so a PR's build can be tried before merging.
- GitHub Actions is free for public repositories, macOS runners included.
- **`.github/workflows/release.yml`** runs when a `v*` tag is pushed. It checks the tag matches `CFBundleShortVersionString` in `Resources/Info.plist`, tests, builds, packages and opens a **draft** release with `Menuki-<version>.dmg` and `.zip`, plus `Menuki.dmg`. That last one is the same disk image under its old name: the updater in Menuki 0.6.0 to 0.7.2 and the website look for exactly that, so releases still need it. Review the notes and publish it by hand.

`./scripts/package.sh` makes the same files locally from `build/Menuki.app`: a disk image that opens to Menuki next to an Applications shortcut, and a zip.

To release: bump the version in `Resources/Info.plist`, merge to `main`, then `git tag vX.Y.Z && git push origin vX.Y.Z`. Once the release is published, the [Homebrew tap](https://github.com/rye0x/homebrew-tap) picks it up on its own within a day.

## README demo and screenshots

`scripts/showcase/make-showcase.sh` regenerates `docs/images/menuki-demo.png` (an animated PNG, full color, which GitHub plays like a GIF) and the Settings stills `docs/images/settings-*.png`. It builds a scene from Menuki's real views in demo mode, the menu bar, the panel and the 7-day stats popover, over a waves wallpaper with a drawn pointer, then films it like a screen recording: the camera zooms into the menu bar, then the panel, inside a MacBook-style display. The shot list is at the top of `scripts/showcase/MakeAnimation.swift`. The demo is rendered 1440 pixels wide, twice the 720 the README shows, so it stays sharp on Retina displays; keep every camera at least as wide as that, or the zoom upscales and blurs. It records only its own windows with ScreenCaptureKit, so nothing else on your screen, and nothing from your accounts, ends up in a frame.

The script opens windows above everything else for about 20 seconds, so leave the Mac alone while it runs. Your terminal needs Screen Recording permission. Run it after UI changes that show up in the README.

## Project layout

```
Sources/
  App/            entry point and demo data
  Accounts/       account settings, providers, login folders, saved accounts
  Usage/          usage models and the refresh store
  Notifications/  when to alert, the notification text, the sound library and posting
  Updates/        the daily check for a newer release on GitHub
  Providers/      one folder per service: login, usage request, local history format
  Stats/          7-day stats, pricing, and the history file reader
  MenuBar/        menu bar styles and drawing
  Panel/          the panel that opens from the menu bar
  Holidays/       the gift and greeting in Settings, every December 20 to 27 and January 1
  Settings/       the Settings window, one folder per page
  DesignSystem/   colors, themes, logos and shared views
  Shared/         formatting and links
Resources/        bundled into the app: Info.plist, icon, provider logos, notification sounds, holiday sprites and chime
Tests/            Swift Testing suites and fixtures
docs/             this guide, the roadmap, README images
scripts/          build.sh, test.sh, the toolchain helper they share, showcase/ for the README demo, sounds/ for the notification sounds
.github/          CI and release workflows
```

## Adding a provider

1. Add a case to `Provider` in `Sources/Accounts/Provider.swift`: its name, tag, CLI tool, default folder and logo. Put the logo SVG in `Resources/Logos/` and credit its source in `Resources/Logos/README.md`.
2. Add `Sources/Providers/<Name>/` with a client that reads the tool's login and returns `UsageWindow`s, and a branch for it in `fetchUsage` in `Sources/Providers/ProviderClient.swift`.
3. For 7-day stats, add a parser for the tool's local history and a `HistoryReader` for it in `Sources/Stats/StatsStore.swift`.
4. Add tests in `Tests/` for the login, the usage response and the history format, including bad input.
5. Update the Privacy page if Menuki reads a new file; it describes the services in general terms, so a new provider's address only needs to live in its `Sources/Providers/` folder.

## Toolchain notes

- `scripts/toolchain.sh` picks a macOS SDK the installed compiler can build against. Command Line Tools can ship an SDK newer than their compiler; it falls back to the newest one that works. Set `MENUKI_SDK` to force one.
- It finds Swift Testing in either Command Line Tools or Xcode.
- Tests build with `-disable-cross-import-overlays` because some Command Line Tools installs ship an empty `_Testing_Foundation` module. Menuki's tests don't need it.
- If `swift package` crashes on launch, that's a broken Command Line Tools install; it doesn't affect these scripts. Reinstalling the tools fixes it.
