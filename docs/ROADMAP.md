# Roadmap

Where Menuki is going. Nothing here is promised or dated; open an issue to ask for something or to help.

## Providers

| Provider | Status | Notes |
|----------|--------|-------|
| Claude Code | ✅ Supported | Session, weekly and per-model limits; 7-day stats with estimated cost |
| Codex (ChatGPT) | ✅ Supported | Session and weekly limits; 7-day token stats |
| Cursor (Grok Build) | 🧪 Beta | Monthly or weekly limits, model pools and on-demand spend, through the `grok` command-line login |
| Gemini | 🧪 Beta | Session and weekly limits through Google's Antigravity CLI (`agy`), which replaced Gemini CLI for personal accounts in June 2026 |
| Others | 💡 Ideas welcome | Open an issue with the tool you use |

## Windows and Linux

Native Windows and Linux versions are planned, so Menuki works wherever you use your AI tools. Today it's native SwiftUI and runs on macOS only. The plan, keeping each app native to its system and local first like the Mac app:

- **Shared core in Rust** (`menuki-core`): provider clients, logins, history parsing, pricing and stats, tested once and used by every app.
- **Windows:** WinUI 3 with a notification-area icon. Tray icons are images, not text, so Windows gets icon styles (ring, battery, dot) and the numbers live in the panel.
- **Linux:** GTK 4 with libadwaita and a StatusNotifierItem tray icon (KDE and Ubuntu; GNOME needs the AppIndicator extension).
- **macOS** moves onto the shared core once it's stable.

## Cost for GPT models

Codex accounts show tokens only. Estimated cost needs OpenAI's current API prices and model IDs from an official source, the way Claude's come from Anthropic's pricing page.
