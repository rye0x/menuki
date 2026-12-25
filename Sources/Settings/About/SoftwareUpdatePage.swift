import SwiftUI

/// The installed version, the latest release on GitHub, and whether Menuki checks and downloads on its own.
struct SoftwareUpdatePage: View {
    @ObservedObject private var updates = UpdateChecker.shared
    @AppStorage(CHECKS_FOR_UPDATES_KEY) private var checksAutomatically = true
    @AppStorage(DOWNLOADS_UPDATES_KEY) private var downloadsAutomatically = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "Software Update", subtitle: "Menuki \(appVersion) (build \(appBuild))")
            SettingsCard {
                UpdateStatusRow(updates: updates)
                if let problem = updates.problem {
                    Text(problem).font(.system(size: 11)).foregroundStyle(.red)
                }
            }
            SettingsCard {
                SettingsRow(title: "Check for updates automatically", detail: "Once a day, from GitHub, with a notification when there's one.") {
                    Toggle("Check for updates automatically", isOn: $checksAutomatically).toggleStyle(.switch).labelsHidden()
                }
                Divider()
                SettingsRow(title: "Download updates automatically", detail: "So the update is ready when you are.") {
                    Toggle("Download updates automatically", isOn: $downloadsAutomatically).toggleStyle(.switch).labelsHidden()
                }
                .disabled(!checksAutomatically)
            }
        }
        .onChange(of: checksAutomatically) { Task { await updates.automaticChecksChanged() } }
        .onChange(of: downloadsAutomatically) { _, isOn in
            if isOn { Task { await updates.download() } }
        }
    }
}

/// What the latest check found, with the one action that fits: check or update.
private struct UpdateStatusRow: View {
    @ObservedObject var updates: UpdateChecker

    var body: some View {
        SettingsRow(title: title, detail: detail) { action }
    }

    private var title: String {
        switch updates.status {
        case .idle: return "Check for a new version"
        case .checking: return "Checking…"
        case .upToDate: return "Menuki is up to date"
        case .available(let release): return "\(release.name) is available"
        case .downloading(let release): return "Downloading \(release.name)…"
        case .downloaded(let release, _): return "\(release.name) is ready to install"
        case .installing(let release): return "Installing \(release.name)…"
        }
    }

    private var detail: String? {
        switch updates.status {
        case .downloaded, .installing: return "Menuki closes and reopens by itself."
        case .available(let release), .downloading(let release):
            return release.publishedAt.map { "Released \($0.formatted(date: .abbreviated, time: .omitted))" }
        case .idle, .checking, .upToDate:
            return updates.lastChecked.map { "Last checked \($0.formatted(.relative(presentation: .named)))" }
        }
    }

    @ViewBuilder private var action: some View {
        switch updates.status {
        case .idle, .upToDate:
            Button("Check Now") { Task { await updates.checkNow() } }
        case .checking, .downloading, .installing:
            ProgressView().controlSize(.small)
        case .available(let release):
            HStack(spacing: 8) {
                Link("What's New", destination: release.pageURL)
                Button("Update") { Task { await updates.update() } }.buttonStyle(.borderedProminent)
            }
        case .downloaded:
            Button("Install and Relaunch") { Task { await updates.update() } }.buttonStyle(.borderedProminent)
        }
    }
}
