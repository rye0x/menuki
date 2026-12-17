<p align="center"><img src="Resources/icon.png" width="128" alt="Tokki bunny app icon"></p>

<h1 align="center">Tokki</h1>

<p align="center">
  <b>An AI usage monitor for your macOS menu bar.</b><br>
  One tiny native app for the plan limits and token usage of all your AI tools and accounts, organized in one place.
</p>

<p align="center">
  <sub>Claude Code works today. Codex, Gemini CLI, Cursor and more are a work in progress.</sub>
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-black">
  <img alt="Swift" src="https://img.shields.io/badge/SwiftUI-native-F7C948">
  <img alt="MIT license" src="https://img.shields.io/badge/license-MIT-ADA8FF">
  <img alt="PRs welcome" src="https://img.shields.io/badge/PRs-welcome-9FC892">
</p>

<p align="center">
  <img src="docs/tokki.gif" width="720" alt="A click on Tokki in the macOS menu bar opens a panel with usage for Claude, ChatGPT and Gemini accounts">
</p>

<p align="center"><sub>Sample data. ChatGPT and Gemini are shown as a preview: they're a work in progress.</sub></p>

## Why

Every AI tool has its own limits: session windows, weekly caps, monthly quotas. Checking them means opening each tool and each account one by one. Tokki keeps them all in the menu bar instead: `P 24% W 42%` at a glance, details one click away.

## Providers

| Provider | Status | What Tokki shows |
|----------|--------|------------------|
| Claude Code | ✅ Supported | 5-hour session and weekly limits, per-model weekly limits, reset times |
| Codex (ChatGPT) | 🚧 WIP | Session and weekly limits |
| Gemini CLI | 🚧 WIP | Daily request quota |
| Cursor | 🚧 WIP | Monthly plan usage |
| Others | 💡 Ideas welcome | Open an issue with the tool you use |

The goal: every AI subscription you pay for, organized in one menu bar app, across personal and work accounts.

## Features

- **Menu bar usage:** each account's current week (or session, or whichever is closest to its limit), right next to the clock.
- **Every limit:** 5-hour session, weekly, and per-model weekly limits, with reset times.
- **Several accounts:** personal and work side by side; for Claude Code, any config folder (`CLAUDE_CONFIG_DIR`).
- **Clear at a glance:** every account card is tagged with its service (Claude, and soon others), so you never have to open Settings to tell them apart.
- **Customizable:** add, reorder, rename and color accounts in Settings; choose which appear in the menu bar.
- **Polite refresh:** every 15, 30 or 60 minutes and when you open it; backs off on rate limits and keeps the last numbers.
- **Native and light:** SwiftUI, light and dark mode, no Dock icon, no dependencies.
- **Private:** reuses the logins your AI tools already have, stores nothing, and talks only to each provider's own API.

## Install

### Download

1. Get `Tokki.zip` from the [latest release](https://github.com/rye0x/tokki/releases/latest) and unzip it.
2. Move `Tokki.app` to your Applications folder.
3. Open Tokki. Because it isn't signed with an Apple developer certificate yet, macOS blocks it the first time:
   - **macOS 15 Sequoia and later:** click **Done**, then go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to Tokki. Confirm with your password.
   - **macOS 14 Sonoma:** right-click Tokki → **Open**, then click **Open**.

   You only need to do this once.

Needs macOS 14 or later on an Apple Silicon Mac.

### Build from source

Needs macOS 14 or later and the Xcode Command Line Tools (`xcode-select --install`).

```sh
git clone https://github.com/rye0x/tokki.git
cd tokki
./build.sh
open build/Tokki.app
```

## Setup

### Claude Code

1. **Sign in to Claude Code.** Run `claude` in Terminal and log in (`/login`). Tokki reuses that login and never asks for your password.
2. **Allow Keychain access.** On first refresh macOS asks whether `security` may use "Claude Code-credentials". Enter your Mac password and click **Always Allow**.
3. **More Claude accounts (optional).** Give each account its own config folder with a shortcut in `~/.zshrc`:

   ```sh
   alias claude-work='CLAUDE_CONFIG_DIR=$HOME/.claude-work claude'
   ```

   Run `claude-work`, log in with the other account, then in Tokki open **Settings → Accounts**, click **+** and pick `~/.claude-work` as its login. Tokki lists every Claude Code folder on your Mac with the email signed in there.

### Other providers

Not available yet. Follow the repo or open an issue for the one you need.

### Troubleshooting

| Message | Fix |
|---------|-----|
| No Claude Code login | That folder was never logged in. Run Claude Code with it and log in, or pick another login. |
| Keychain access was denied | Quit and reopen Tokki, then click **Always Allow**. |
| Login expired | Open Claude Code for that account once. Tokki picks up the renewed login. |
| Rate limited | Anthropic limits how often usage can be checked. Tokki waits and retries on its own. |

## Settings

Open Settings with the gear in the panel.

- **Accounts:** add and remove accounts, drag to reorder, rename, set the menu bar label, pick a color, and choose which accounts appear in the menu bar.
- **Service and login:** pick the provider, then which login the account reads. For Claude Code, Tokki lists each config folder with the email signed in there.
- **General:** refresh interval and launch at login.

On first launch Tokki adds `~/.claude` and every `~/.claude-*` folder Claude Code has used.

## Contributing

PRs are welcome! The most wanted: support for the WIP providers above (Codex, Gemini CLI, Cursor). Bug fixes and design polish are great too.

To add a provider:

1. Add a case to `Provider` in `Sources/Accounts.swift`.
2. Add a branch for it in `fetchUsage` in `Sources/Usage.swift` that returns a list of `UsageWindow`s.

For screenshots, `open build/Tokki.app --args --demo` shows sample data without touching the Keychain.

## Notes

- Unofficial. Not affiliated with or endorsed by Anthropic or any other AI provider.
- Some usage endpoints are undocumented and may change without notice.

## License

[MIT](LICENSE)
