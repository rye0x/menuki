<p align="center"><img src="Resources/icon.png" width="128" alt="Tokki icon"></p>

# Tokki

A small macOS menu bar app that shows how much of your AI plan limits you have used, across several accounts.

The menu bar shows the highest limit for each account (`P 24%  W 42%`). Click it to see every limit, when each one resets, and the plan.

<p align="center">
  <img src="docs/panel-light.png" width="264" alt="Tokki in light mode">
  <img src="docs/panel-dark.png" width="264" alt="Tokki in dark mode">
</p>

<sub>Screenshots use sample data.</sub>

## Supported services

| Service | What it shows |
|---------|---------------|
| Claude Code | 5-hour session and weekly limits, the same as `/usage` |

More can be added: see [Adding a service](#adding-a-service).

## Build and run

Needs macOS 14 or later and the Xcode Command Line Tools (`xcode-select --install`).

```sh
./build.sh
open build/Tokki.app
```

On first launch macOS asks whether `security` may read "Claude Code-credentials". Click **Always Allow**.

## Settings

Open Settings with the gear in the panel.

- **Accounts:** add and remove accounts, drag to reorder, rename, set the menu bar label, pick a color, and choose which accounts appear in the menu bar.
- **Config folder:** for Claude Code, the folder you use with `CLAUDE_CONFIG_DIR`. Leave it empty for the default `~/.claude`.
- **General:** refresh every 15, 30 or 60 minutes, and launch at login.

On first launch Tokki adds `~/.claude` and every `~/.claude-*` folder Claude Code has used.

## How it works

- Reads each account's Claude Code login from the macOS Keychain. Nothing is stored or sent anywhere except Anthropic's API.
- Refreshes on a timer, and whenever you open the panel (at most once a minute).
- If the API rate-limits it (HTTP 429), it keeps the last numbers and backs off before trying again.
- Bars use the account's color, then turn orange at 75% and red at 90%.

If an account says **Login expired**, open Claude Code for that account once. Tokki picks up the new login on its next refresh.

## Adding a service

1. Add a case to `Provider` in `Sources/Accounts.swift`.
2. Add a branch for it in `fetchUsage` in `Sources/Usage.swift` that returns a list of `UsageWindow`s.

## App icon

The icon is drawn in code. Regenerate it with `./Tools/make-icns.sh`.

## Notes

- Unofficial. Not affiliated with or endorsed by Anthropic.
- The Claude usage endpoint is undocumented and may change without notice.
