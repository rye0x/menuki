import SwiftUI

/// What Tokki reads, sends and keeps. Every statement here must stay true to the code:
/// network calls live in Sources/Providers, and the only things saved are in UserDefaults.
struct PrivacyPage: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "Privacy", subtitle: "Local first. Your logins and usage stay on this Mac.")
            SettingsCard {
                InfoPoint(symbol: "network", title: "Only your providers are contacted",
                          detail: "To check your limits, Tokki sends requests to api.anthropic.com and chatgpt.com, with the login you already use there. There is no Tokki server, no account, no analytics, no tracking and no crash reporting.")
                Divider()
                InfoPoint(symbol: "key", title: "Logins stay where they are",
                          detail: "Tokki reads Claude Code's login from your macOS Keychain and Codex's from its auth.json each time it checks usage. It never copies, stores or sends them anywhere else.")
                Divider()
                InfoPoint(symbol: "internaldrive", title: "What Tokki saves, on this Mac only",
                          detail: "Your accounts' names, labels, colors and config folder paths, and your preferences. No passwords, tokens, emails or usage history are saved.")
                Divider()
                InfoPoint(symbol: "chart.bar", title: "Stats are read, never uploaded",
                          detail: "The 7-day stats come from your tools' own history files on this Mac. Tokki reads them in memory to add up tokens and cost; nothing leaves your Mac.")
            }
            SectionLabel(text: "Remove everything")
            SettingsCard {
                InfoPoint(symbol: "trash", title: "Uninstall Tokki") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Quit Tokki, move it to the Trash, then clear its preferences in Terminal:")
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
