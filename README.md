<p align="center"><img src="docs/images/icon-no-outline.png" width="128" alt="Menuki bunny app icon"></p>

<h1 align="center">Menuki</h1>

<p align="center">
  <b>Your AI plan limits, right in your Mac's menu bar.</b><br>
  See how much of Claude or ChatGPT or any AI you've used, across all your accounts, at a glance.
</p>

<p align="center"><sub>Formerly <b>Tokki</b>. Same bunny, new name.</sub></p>

<p align="center">
  <b>Local first.</b> Your logins, usage and history stay on your Mac. No account, no server, no tracking.
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-black">
  <img alt="Free and open source" src="https://img.shields.io/badge/free-open%20source-9FC892">
  <img alt="MIT license" src="https://img.shields.io/badge/license-MIT-ADA8FF">
  <a href="https://buymeacoffee.com/rye0x"><img alt="Buy me a coffee" src="https://img.shields.io/badge/buy%20me%20a%20coffee-F7C948?logo=buymeacoffee&logoColor=black"></a>
</p>

<p align="center">
  <img src="docs/images/menuki-demo.png" width="720" alt="Zooming into Menuki in the menu bar: clicking it opens a panel with each account's limits, and hovering an account's 7-day row shows its tokens, models and estimated cost">
</p>

## What it does

- **See your limits at a glance.** Your session and weekly usage sit next to the clock, for every account.
- **Know when they reset.** Click for every limit and the time it resets.
- **See your week.** Hover an account for tokens, favorite model and an estimated cost.
- **Stay up to date.** When a new version is out, Settings tells you. One click updates Menuki and reopens it.
- **Get a heads-up.** A notification when a limit nears its end, hits it, or refills, with a little "minuuukii!" call by default. Choose when refills notify you and which sound plays, from Menuki's own, the Mac's, or one you add, for every account or each one.
- **Make it yours.** Eleven menu bar styles, six color themes, dark or light.

Works with **Claude Code** and **Codex (ChatGPT)**, plus, in beta, **Cursor** (now called Grok Build) and **Gemini** (through Antigravity) on macOS. Beta services haven't been tested with real accounts yet; [tell us](https://github.com/rye0x/menuki/issues) if a number looks wrong. More services, and native **Windows** and **Linux** versions, are on the [roadmap](docs/ROADMAP.md).

## Install

1. Download the `.dmg` from the [latest release](https://github.com/rye0x/menuki/releases/latest) and open it.
2. Drag Menuki onto the Applications shortcut. (Prefer a zip? It's there too.)
3. Open Menuki. Because it isn't signed with an Apple developer certificate yet, macOS blocks it the first time:
   - **macOS 15 Sequoia and later:** click **Done**, then go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to Menuki. Confirm with your password.
   - **macOS 14 Sonoma:** right-click Menuki → **Open**, then click **Open**.

   You only need to do this once.

### With Homebrew

```sh
brew install --cask rye0x/tap/menuki
```

Press **y** when Homebrew asks to trust the cask, then open Menuki and allow it as in step 3. If you already have Menuki from the DMG, quit it and add `--force` after `--cask`, so Homebrew can replace it; your accounts and settings stay. `brew upgrade --cask rye0x/tap/menuki` updates it.

### Coming from Tokki?

Tokki is now Menuki. Install Menuki as above, then quit Tokki and move it to the Trash. On its first launch Menuki brings over your accounts, theme, menu bar style and notification settings, so there's nothing to set up again. If Tokki opened at login, remove it in **System Settings → General → Login Items** and turn **Launch at login** on in Menuki's General settings.

Needs macOS 14 or later on an Apple Silicon Mac. On first launch Menuki adds every Claude Code, Codex and Cursor login it finds on your Mac.

## Setup

Install [Claude Code](https://code.claude.com/docs/en/setup), [Codex](https://github.com/openai/codex) or the Grok Build command-line tool (`grok`, for Cursor accounts), open Menuki, and it finds every login already on your Mac.

To add an account, open **Settings → Accounts → Add Account**. It's a guide: Menuki shows each command with a **Copy** button, **Open Terminal** opens Terminal, and you paste and run the commands yourself. Menuki never runs anything for you.

1. **Pick the service and the login:** your main login, or another account such as "Work".
2. **Another account: make a shortcut.** Each account keeps its login in its own folder, such as `~/.claude-work`. Menuki shows the line that adds a `claude-work` shortcut to `~/.zshrc`, the settings file Terminal reads when it opens:

   ```sh
   echo "alias claude-work='CLAUDE_CONFIG_DIR=\"\$HOME/.claude-work\" claude'" >> ~/.zshrc
   source ~/.zshrc
   ```

3. **Sign in.** Run `claude-work` (or `claude` for your main login) and sign in; type `/login` if it doesn't ask. For Codex, run `codex-work login`; for Cursor, `grok-work login`. Menuki shows "Signed in as …" as soon as it sees the login.
4. **Click Add Account.** The first time Menuki checks a Claude login, macOS asks whether `security` may use "Claude Code-credentials". Enter your Mac password and click **Always Allow**.

An account that isn't signed in shows a **Sign In…** button next to its login in **Settings → Accounts**, with the command to run.

### When something goes wrong

| Menuki says | What to do |
|------------|------------|
| No Claude Code login | That folder was never signed in. Click **Open Settings** under the message, then **Sign In…** for the command to run, or pick another login. |
| Keychain access was denied | Quit and reopen Menuki, then click **Always Allow** when macOS asks. |
| No Codex login | Click **Open Settings**, then **Sign In…** for the command to run, or pick another login. |
| No Cursor login | Menuki reads the login of the `grok` command-line tool, not the Cursor app's. Run `grok login` and sign in with your Cursor account. |
| Install or update Antigravity CLI | Gemini limits come from Google's [Antigravity CLI](https://antigravity.google/docs/cli/getting-started). Install it, then run `agy login`. |
| Login expired | Menuki has Claude Code and Codex renew an expired login on their own, a few minutes before it ends, so this means that didn't work: the sign-in itself ended, the tool isn't in a usual place (`~/.local/bin` or Homebrew), or Claude Code is older than 2.1.317. Open the tool for that account once and sign in if it asks. For Cursor, run `grok`. **Open Settings** takes you to the account. |
| An open Claude Code session is renewing this login | Only one program can renew a login at a time, and a session left open while the Mac slept can hold on to it. Menuki tries again every minute. If the message stays, send any message in that session. |
| Rate limited | The service limits how often usage can be checked. Menuki waits and tries again on its own. If it keeps happening, pick a longer **Refresh** time in **Settings → General**. |

Signed in to a different account, or added a login folder? Click **Refresh** in **Settings → Accounts**. Menuki rereads every login and checks usage again, no restart needed.

Still stuck? The [wiki](https://github.com/rye0x/menuki/wiki) has more guides and answers, or [open an issue](https://github.com/rye0x/menuki/issues).

## Settings

<table>
  <tr>
    <td><img src="docs/images/settings-accounts.png" alt="Accounts: drag to reorder, pick each account's service and login, and Refresh after signing in to another account"></td>
    <td><img src="docs/images/settings-notifications.png" alt="Notifications: warn at 50, 75 or 90 percent, when to be told usage refilled, and a sound, for every account or each one"></td>
  </tr>
  <tr>
    <td align="center"><sub>Your accounts</sub></td>
    <td align="center"><sub>Notifications and sounds</sub></td>
  </tr>
  <tr>
    <td><img src="docs/images/settings-appearance.png" alt="Appearance: dark, light or system, and six color themes"></td>
    <td><img src="docs/images/settings-menubar.png" alt="Menu Bar: eleven styles with a light and dark preview"></td>
  </tr>
  <tr>
    <td align="center"><sub>Themes and dark mode</sub></td>
    <td align="center"><sub>Menu bar styles</sub></td>
  </tr>
</table>

## Private by design

Your logins and usage never leave your Mac. Menuki only talks to the AI services you add, to check your limits, and to GitHub once a day to see if there's a new version (you can turn that off). No account, no tracking. [Read more](docs/PRIVACY.md).

## Support Menuki

Menuki is free and made in spare time. If it saves you from a surprise rate limit, you can buy me a coffee. Thank you!

<a href="https://buymeacoffee.com/rye0x"><img src="https://cdn.buymeacoffee.com/buttons/v2/default-yellow.png" alt="Buy Me a Coffee" height="48"></a>

## Free and open source

Menuki is free under the [MIT License](LICENSE). [Wiki](https://github.com/rye0x/menuki/wiki) · [Terms of use](docs/TERMS.md) · [Roadmap](docs/ROADMAP.md) · [Contributing](docs/DEVELOPMENT.md) · [Report a problem](https://github.com/rye0x/menuki/issues)

<sub>Unofficial. Not affiliated with or endorsed by Anthropic, OpenAI or any other provider. Product names and logos belong to their owners.</sub>
