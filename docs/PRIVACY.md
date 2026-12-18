# Privacy

Tokki is local first: everything it knows stays on your Mac. The same points are in **Settings → Privacy**.

## Only your providers are contacted

To check your limits, Tokki sends requests to `api.anthropic.com` (Claude Code) and `chatgpt.com` (Codex), using the login you already use there. There is no Tokki server, no Tokki account, no analytics, no tracking and no crash reporting.

## Logins stay where they are

Tokki reads Claude Code's login from your macOS Keychain, and Codex's from its `auth.json`, each time it checks usage. It never copies, stores or sends them anywhere else.

## What Tokki saves, on your Mac only

Your accounts' names, labels, colors and folder paths, and your preferences, in Tokki's macOS preferences. No passwords, tokens, emails or usage history are saved.

## Stats are read, never uploaded

The 7-day stats come from your tools' own history files on your Mac. Tokki adds them up in memory; nothing leaves your Mac.

## Removing everything

Quit Tokki, move it to the Trash, then run this in Terminal:

```sh
defaults delete io.github.rye0x.tokki
```

Your Claude Code and Codex logins and history are not touched.

## Check it yourself

Tokki is open source. Every network request is in [`Sources/Providers/`](../Sources/Providers), and the only saved data is in [`Sources/Accounts/`](../Sources/Accounts) and the settings pages.
