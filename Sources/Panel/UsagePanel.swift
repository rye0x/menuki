import SwiftUI

struct UsagePanel: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var accounts: AccountsStore
    @ObservedObject var stats: StatsStore
    @ObservedObject private var updates = UpdateChecker.shared
    @Environment(\.openSettings) private var openSettings
    /// Account colors come from the theme, so the panel is rebuilt when it changes.
    @AppStorage(THEME_KEY) private var theme = Theme.menuki

    var body: some View {
        VStack(spacing: 8) {
            header
            if let release = updates.newerRelease { UpdateBanner(release: release) }
            if accounts.accounts.isEmpty {
                VStack(spacing: 4) {
                    Text("No accounts yet.").foregroundStyle(.secondary)
                    Link("Set up Menuki", destination: SETUP_GUIDE_URL)
                }
                .font(.system(size: 11)).padding(.vertical, 8)
            } else if accounts.shownAccounts.isEmpty {
                VStack(spacing: 4) {
                    Text("All accounts are hidden.").foregroundStyle(.secondary)
                    Button("Show Accounts in Settings") { open(.accounts) }.buttonStyle(.link)
                }
                .font(.system(size: 11)).padding(.vertical, 8)
            }
            ForEach(accounts.shownAccounts) { account in
                AccountCard(account: account, state: store.states[account.id], stats: stats)
            }
        }
        .id(theme)
        .padding(10)
        .frame(width: 264)
        .background(AdaptiveGlass(dark: .popover, light: .headerView).ignoresSafeArea())
        .task { await refreshAll() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            Task { await refreshAll() }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            HStack(spacing: 5) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 16, height: 16)
                Text("Menuki").font(.system(size: 12.5, weight: .bold, design: .rounded))
                if Demo.isEnabled {
                    Text("Demo")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(themeAccent, in: Capsule())
                        .foregroundStyle(INK)
                        .help("Sample data, not your real usage")
                }
            }
            Spacer()
            if store.isRefreshing {
                ProgressView().controlSize(.mini).frame(width: 12)
            } else {
                iconButton("arrow.clockwise", label: "Refresh") { Task { await refreshAll(force: true) } }
            }
            iconButton("gearshape", label: "Settings") { open(.accounts) }
            iconButton("power", label: "Quit Menuki") { NSApp.terminate(nil) }
        }
        .padding(.horizontal, 2)
        .frame(height: 18)
    }

    private func refreshAll(force: Bool = false) async {
        async let limits: Void = store.refresh(force: force)
        async let history: Void = stats.load(accounts.shownAccounts, force: force)
        async let update: Void = updates.checkIfDue()
        _ = await (limits, history, update)
    }

    private func open(_ page: SettingsPage) {
        UserDefaults.standard.set(page.rawValue, forKey: SETTINGS_PAGE_KEY)
        openSettings()
        NSApp.activate(ignoringOtherApps: true)
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .medium)).frame(width: 12)
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .help(label)
        .accessibilityLabel(label)
    }
}

/// Shown at the top of the panel when GitHub has a newer Menuki.
struct UpdateBanner: View {
    let release: Release

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.down.circle.fill").foregroundStyle(themeAccent)
            Text("Menuki \(release.version) is available").fontWeight(.medium)
            Spacer(minLength: 4)
            Link("Download", destination: release.pageURL).fontWeight(.semibold)
        }
        .font(.system(size: 11))
        .padding(.horizontal, 10).padding(.vertical, 7)
        .background(GLASS_CARD_FILL, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(GLASS_CARD_STROKE))
    }
}
