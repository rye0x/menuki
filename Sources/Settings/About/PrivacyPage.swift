import SwiftUI

/// What Menuki reads, sends and keeps. Every statement here must stay true to the code:
/// network calls live in Sources/Providers and Sources/Updates, the only things saved are in UserDefaults,
/// and Sources/Accounts/LoginSetup.swift only builds commands for the user to run.
struct PrivacyPage: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "Privacy", subtitle: "Local first. Your logins and usage stay on this Mac.")
            SettingsCard {
                InfoPoint(symbol: "network", title: "Only the services you add are contacted",
                          detail: "To check your limits, Menuki asks each AI service you add for your usage, with the login you already use there. There is no Menuki server, no account, no analytics, no tracking and no crash reporting.")
                Divider()
                InfoPoint(symbol: "arrow.down.circle", title: "Update checks",
                          detail: "Once a day, Menuki asks GitHub for its latest version number. Nothing about you or your usage is sent. Turn it off in General.")
                Divider()
                InfoPoint(symbol: "key", title: "Logins stay where they are",
                          detail: "Menuki reads each tool's login where the tool keeps it, such as Claude Code's in your macOS Keychain or Codex's auth.json, each time it checks usage. It never copies, stores or sends them anywhere else.")
                Divider()
                InfoPoint(symbol: "internaldrive", title: "What Menuki saves, on this Mac only",
                          detail: "Your accounts' names, labels, colors and config folder paths, and your preferences. No passwords, tokens, emails or usage history are saved.")
                Divider()
                InfoPoint(symbol: "terminal", title: "You run every command",
                          detail: "Add Account shows the commands that set up a login, such as a claude-work shortcut for ~/.zshrc. You copy and run them in Terminal yourself; Menuki never runs commands or changes your files.")
                Divider()
                InfoPoint(symbol: "chart.bar", title: "Stats are read, never uploaded",
                          detail: "The 7-day stats come from your tools' own history files on this Mac. Menuki reads them in memory to add up tokens and cost; nothing leaves your Mac.")
                Divider()
                InfoPoint(symbol: "bell", title: "Notifications stay on this Mac",
                          detail: "Usage alerts are local macOS notifications, worked out from the limits Menuki already checks. Nothing extra is sent anywhere.")
            }
            SectionLabel(text: "Remove everything")
            SettingsCard {
                InfoPoint(symbol: "trash", title: "Uninstall Menuki") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Quit Menuki, move it to the Trash, then clear its preferences in Terminal:")
                        Text("defaults delete \(PREFERENCES_DOMAIN)")
                            .font(.system(size: 11, design: .monospaced)).foregroundStyle(.primary)
                            .textSelection(.enabled)
                        Text("Your Claude Code and Codex logins and history are not touched.")
                    }
                }
            }
            Link("Read the privacy section on GitHub", destination: PRIVACY_URL).font(.system(size: 11.5))
        }
    }
}
