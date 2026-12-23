import SwiftUI

/// What Menuki reads, sends and keeps. Every statement here must stay true to the code:
/// network calls live in Sources/Providers and Sources/Updates, the only things saved are in UserDefaults,
/// and Sources/Accounts/LoginSetup.swift only builds commands for the user to run.
struct PrivacyPage: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "Privacy", subtitle: "Everything stays on this Mac.")
            SettingsCard {
                InfoPoint(symbol: "network", title: "No Menuki server",
                          detail: "Menuki only talks to the AI services you add, and GitHub for updates. No account, analytics or tracking.")
                Divider()
                InfoPoint(symbol: "key", title: "Your logins stay put",
                          detail: "Read from where each tool keeps them. Never copied or sent anywhere else. When a Claude Code or Codex login expires, Menuki has that tool renew it. For Gemini, Google's own tool reads its login.")
                Divider()
                InfoPoint(symbol: "internaldrive", title: "Saved on this Mac only",
                          detail: "Account names, colors and folders, and your settings. Stats are read from your tools' history and never uploaded.")
                Divider()
                InfoPoint(symbol: "arrow.down.circle", title: "Updates come from GitHub",
                          detail: "Menuki checks GitHub for new versions, and installs one only when you click Update. Nothing about you is sent.")
            }
            SectionLabel(text: "Uninstall")
            SettingsCard {
                InfoPoint(symbol: "trash", title: "Remove Menuki") {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Move it to the Trash, then run:")
                        Text("defaults delete \(PREFERENCES_DOMAIN)")
                            .font(.system(size: 11, design: .monospaced)).foregroundStyle(.primary)
                            .textSelection(.enabled)
                    }
                }
            }
            Link("Full privacy details on GitHub", destination: PRIVACY_URL).font(.system(size: 11.5))
        }
    }
}
