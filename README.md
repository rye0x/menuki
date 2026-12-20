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
- **Stay up to date.** Menuki tells you when a new version is out, with a link to download it.
- **Get a heads-up.** A notification when a limit nears its end, hits it, or refills, with a little "minuuukii!" call by default. Choose when refills notify you and which sound plays, from Menuki's own, the Mac's, or one you add, for every account or each one.
- **Make it yours.** Eleven menu bar styles, six color themes, dark or light.

Works with **Claude Code** and **Codex (ChatGPT)** on macOS. More services, and native **Windows** and **Linux** versions, are on the [roadmap](docs/ROADMAP.md).

## Install

1. Download `Menuki.dmg` from the [latest release](https://github.com/rye0x/menuki/releases/latest) and open it.
2. Drag Menuki onto the Applications shortcut. (Prefer a zip? `Menuki.zip` is there too.)
3. Open Menuki. Because it isn't signed with an Apple developer certificate yet, macOS blocks it the first time:
   - **macOS 15 Sequoia and later:** click **Done**, then go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to Menuki. Confirm with your password.
   - **macOS 14 Sonoma:** right-click Menuki → **Open**, then click **Open**.

   You only need to do this once.

### Coming from Tokki?

Tokki is now Menuki. Install Menuki as above, then quit Tokki and move it to the Trash. On its first launch Menuki brings over your accounts, theme, menu bar style and notification settings, so there's nothing to set up again. If Tokki opened at login, remove it in **System Settings → General → Login Items** and turn **Launch at login** on in Menuki's General settings.

Needs macOS 14 or later on an Apple Silicon Mac. On first launch Menuki adds every Claude Code and Codex login it finds on your Mac.

## Setup

### Claude Code

1. **Sign in to Claude Code.** Run `claude` in Terminal and log in with `/login`. Menuki reuses that login and never asks for your password.
2. **Allow Keychain access.** The first time Menuki checks your usage, macOS asks whether `security` may use "Claude Code-credentials". Enter your Mac password and click **Always Allow**.
3. **More Claude accounts (optional).** Give each account its own Claude Code folder with a shortcut in `~/.zshrc`:

   ```sh
   alias claude-work='CLAUDE_CONFIG_DIR=$HOME/.claude-work claude'
   ```

   Run `claude-work` and log in with the other account. Then in Menuki open **Settings → Accounts**, click **Add Account** and pick `~/.claude-work` as its login. Menuki shows each folder with the email signed in there.

### Codex (ChatGPT)

1. **Sign in to Codex.** Run `codex login` and sign in with your ChatGPT account. Menuki reuses that login and never asks for your password.
2. **Add the account** if Menuki didn't find it on its own: in **Settings → Accounts**, click **Add Account**, set **Service** to Codex (ChatGPT) and pick the login.
3. **More ChatGPT accounts (optional).** Give each its own folder:

   ```sh
   alias codex-work='CODEX_HOME=$HOME/.codex-work codex'
   ```

   Then run `codex-work login` and add it in Menuki the same way.

### When something goes wrong

| Menuki says | What to do |
|------------|------------|
| No Claude Code login | That folder was never signed in. Open Claude Code with it and log in, or pick another login. |
| Keychain access was denied | Quit and reopen Menuki, then click **Always Allow** when macOS asks. |
| No Codex login | Run `codex login` for that folder, or pick another login. |
| Login expired | Open Claude Code, or run `codex`, for that account once. Menuki picks up the renewed login. |
| Rate limited | The service limits how often usage can be checked. Menuki waits and tries again on its own. |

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
