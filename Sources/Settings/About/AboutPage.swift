import SwiftUI

let ABOUT_ICON_SIZE: CGFloat = 72

/// Who Menuki is and where to go next. Provider logo credits live in Resources/Logos on GitHub,
/// so this page doesn't grow with every new provider.
struct AboutPage: View {
    @ObservedObject private var updates = UpdateChecker.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            hero
            SettingsCard {
                LinkRow(symbol: "chevron.left.forwardslash.chevron.right", title: "Source code",
                        detail: "Menuki is open source on GitHub.", url: REPO_URL)
                Divider()
                LinkRow(symbol: "sparkles", title: "What's new",
                        detail: "Release notes and downloads.", url: RELEASES_URL)
                Divider()
                LinkRow(symbol: "exclamationmark.bubble", title: "Report a problem",
                        detail: "Open an issue, or ask for a provider you use.", url: ISSUES_URL)
                Divider()
                LinkRow(symbol: "doc.text", title: "License", detail: "MIT License.", url: LICENSE_URL)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(TRADEMARK_NOTICE)
                Link("Provider logo sources", destination: LOGO_CREDITS_URL)
            }
            .font(.system(size: 11)).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var hero: some View {
        HStack(spacing: 16) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: ABOUT_ICON_SIZE, height: ABOUT_ICON_SIZE)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Menuki").font(.system(size: 26, weight: .bold, design: .rounded))
                Text("Your AI plan limits, next to the clock.").font(.system(size: 12.5)).foregroundStyle(.secondary)
                Text("Version \(appVersion)").font(.system(size: 11)).foregroundStyle(.tertiary)
                if let release = updates.newerRelease {
                    Link("Menuki \(release.version) is available. Download", destination: release.pageURL)
                        .font(.system(size: 11, weight: .semibold))
                }
            }
        }
    }
}

/// A row that opens a web page: symbol, title, one-line explanation, and an arrow.
struct LinkRow: View {
    let symbol: String
    let title: String
    let detail: String
    let url: URL

    var body: some View {
        Link(destination: url) {
            HStack(spacing: 12) {
                InfoPoint(symbol: symbol, title: title, detail: detail)
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(.tertiary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.primary)
        .accessibilityHint("Opens \(url.host() ?? "the web page")")
    }
}
