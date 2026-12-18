<p align="center"><img src="docs/images/icon.png" width="128" alt="Tokki bunny app icon"></p>

<h1 align="center">Tokki</h1>

<p align="center">
  <b>Your AI plan limits, right in your Mac's menu bar.</b><br>
  See how much of Claude and ChatGPT you've used, across all your accounts, at a glance.
</p>

<p align="center">
  <b>Local first.</b> Your logins, usage and history stay on your Mac. No account, no server, no tracking.
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-black">
  <img alt="Free and open source" src="https://img.shields.io/badge/free-open%20source-9FC892">
  <img alt="MIT license" src="https://img.shields.io/badge/license-MIT-ADA8FF">
</p>

<p align="center">
  <img src="docs/images/tokki-demo.png" width="720" alt="Clicking Tokki in the menu bar opens a panel with each account's limits; hovering an account's 7-day row shows its tokens, models and estimated cost; Settings shows themes, menu bar styles and accounts">
</p>

## What it does

- **See your limits at a glance.** Your session and weekly usage sit next to the clock, for every account.
- **Know when they reset.** Click for every limit and the time it resets.
- **See your week.** Hover an account for tokens, favorite model and an estimated cost.
- **Make it yours.** Eleven menu bar styles, six color themes, dark or light.

Works with **Claude Code** and **Codex (ChatGPT)** on macOS. More services, and native **Windows** and **Linux** versions, are on the [roadmap](docs/ROADMAP.md).

## Install

1. Download `Tokki.dmg` from the [latest release](https://github.com/rye0x/tokki/releases/latest) and open it.
2. Drag Tokki onto the Applications shortcut. (Prefer a zip? `Tokki.zip` is there too.)
3. Open Tokki. Because it isn't signed with an Apple developer certificate yet, macOS blocks it the first time:
   - **macOS 15 Sequoia and later:** click **Done**, then go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to Tokki. Confirm with your password.
   - **macOS 14 Sonoma:** right-click Tokki → **Open**, then click **Open**.

   You only need to do this once.

Needs macOS 14 or later on an Apple Silicon Mac. On first launch Tokki adds every Claude Code and Codex login it finds on your Mac.

## Setup

### Claude Code

1. **Sign in to Claude Code.** Run `claude` in Terminal and log in with `/login`. Tokki reuses that login and never asks for your password.
2. **Allow Keychain access.** The first time Tokki checks your usage, macOS asks whether `security` may use "Claude Code-credentials". Enter your Mac password and click **Always Allow**.
3. **More Claude accounts (optional).** Give each account its own Claude Code folder with a shortcut in `~/.zshrc`:

   ```sh
   alias claude-work='CLAUDE_CONFIG_DIR=$HOME/.claude-work claude'
   ```

   Run `claude-work` and log in with the other account. Then in Tokki open **Settings → Accounts**, click **Add Account** and pick `~/.claude-work` as its login. Tokki shows each folder with the email signed in there.

### Codex (ChatGPT)

1. **Sign in to Codex.** Run `codex login` and sign in with your ChatGPT account. Tokki reuses that login and never asks for your password.
2. **Add the account** if Tokki didn't find it on its own: in **Settings → Accounts**, click **Add Account**, set **Service** to Codex (ChatGPT) and pick the login.
3. **More ChatGPT accounts (optional).** Give each its own folder:

   ```sh
   alias codex-work='CODEX_HOME=$HOME/.codex-work codex'
   ```

   Then run `codex-work login` and add it in Tokki the same way.

### When something goes wrong

| Tokki says | What to do |
|------------|------------|
| No Claude Code login | That folder was never signed in. Open Claude Code with it and log in, or pick another login. |
| Keychain access was denied | Quit and reopen Tokki, then click **Always Allow** when macOS asks. |
| No Codex login | Run `codex login` for that folder, or pick another login. |
| Login expired | Open Claude Code, or run `codex`, for that account once. Tokki picks up the renewed login. |
| Rate limited | The service limits how often usage can be checked. Tokki waits and tries again on its own. |

Still stuck? [Open an issue](https://github.com/rye0x/tokki/issues).

## Settings

<table>
  <tr>
    <td><img src="docs/images/settings-accounts.png" alt="Accounts: drag to reorder, pick each account's service and login"></td>
    <td><img src="docs/images/settings-appearance.png" alt="Appearance: dark, light or system, and six color themes"></td>
    <td><img src="docs/images/settings-menubar.png" alt="Menu Bar: eleven styles with a light and dark preview"></td>
  </tr>
  <tr>
    <td align="center"><sub>Your accounts</sub></td>
    <td align="center"><sub>Themes and dark mode</sub></td>
    <td align="center"><sub>Menu bar styles</sub></td>
  </tr>
</table>

## Private by design

Your logins and usage never leave your Mac. Tokki only talks to Anthropic and OpenAI to check your limits. No account, no tracking. [Read more](docs/PRIVACY.md).

## Free and open source

Tokki is free under the [MIT License](LICENSE). [Terms of use](docs/TERMS.md) · [Roadmap](docs/ROADMAP.md) · [Contributing](docs/DEVELOPMENT.md) · [Report a problem](https://github.com/rye0x/tokki/issues)

<sub>Unofficial. Not affiliated with or endorsed by Anthropic, OpenAI or any other provider. Product names and logos belong to their owners.</sub>
