# Privacy

Menuki is local first: everything it knows stays on your Mac. The same points are in **Settings → Privacy**.

## Only the services you add are contacted

To check your limits, Menuki asks each AI service you add for your usage, using the login you already use there. Today that's `api.anthropic.com` for Claude Code, `chatgpt.com` for Codex and `api2.cursor.sh` for Cursor. For Gemini, Google's Antigravity tool on your Mac makes the request itself; every address Menuki calls is in [`Sources/Providers/`](../Sources/Providers), one folder per service. There is no Menuki server, no Menuki account, no analytics, no tracking and no crash reporting.

## Updates

Once a day, Menuki asks GitHub (`api.github.com`) for its latest release, so it can tell you when there's a new version. If you click **Update**, it downloads that release's disk image from GitHub, checks that it's intact, replaces itself with the new version and reopens. **Download updates automatically** only downloads it; Menuki never installs an update until you click. Nothing about you, your accounts or your usage is sent. Both are in **Settings → Software Update**.

## Logins stay where they are

Menuki reads each tool's login where the tool keeps it, such as Claude Code's in your macOS Keychain or the `auth.json` files of Codex and Grok Build (formerly Cursor), each time it checks usage. It never copies, stores or sends them anywhere else.

Claude Code and Codex logins expire after a while and are normally renewed when you open the tool. When one has expired or is about to, Menuki runs that tool in the background to renew it, so you don't have to: `claude auth status` (after `claude --version`, because it needs Claude Code 2.1.317 or later) or `codex app-server`. Neither starts a chat or uses any of your limits. The tool renews and saves its own login, exactly as when you open it; Menuki only reads the result. First Menuki checks that `api.anthropic.com` or `chatgpt.com` can be reached.

## What Menuki saves, on your Mac only

Your accounts' names, labels, colors and folder paths, and your preferences, in Menuki's macOS preferences. No passwords, tokens, emails or usage history are saved.

## Menuki never sets things up for you or changes your files

**Add Account** is a guide. It shows the commands that set up a login, such as the `claude-work` shortcut for `~/.zshrc`, and you copy and run them in Terminal yourself. **Open Terminal** only opens Terminal. Menuki then reads your shell profile and the login folder to show when each step is done.

To read usage it runs macOS's `security`, for Claude Code's login, and, only if you add a Gemini account, Google's `agy usage --json`, because Google offers no other way to see those limits. Both only read. The commands that renew an expired login are described above. Menuki never sees your Google login.

To install an update you asked for, it also uses macOS's `hdiutil` to open the downloaded disk image.

## Stats are read, never uploaded

The 7-day stats come from your tools' own history files on your Mac. Menuki adds them up in memory; nothing leaves your Mac.

## Notifications stay on your Mac

Usage alerts are local macOS notifications, worked out from the limits Menuki already checks. A new version of Menuki, and its holiday gifts, are announced the same way, once each. Nothing extra is sent anywhere.

## Removing everything

Quit Menuki, move it to the Trash, then run this in Terminal:

```sh
defaults delete io.github.rye0x.menuki
```

If you used Menuki while it was called Tokki, its old settings live under another name; remove them too with `defaults delete io.github.rye0x.tokki`.

Your Claude Code, Codex and Grok Build logins and history are not touched.

## Check it yourself

Menuki is open source. Every network request is in [`Sources/Providers/`](../Sources/Providers) and [`Sources/Updates/`](../Sources/Updates), and the only saved data is in [`Sources/Accounts/`](../Sources/Accounts) and the settings pages.
