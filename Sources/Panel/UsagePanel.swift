import SwiftUI

struct UsagePanel: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var accounts: AccountsStore
    @ObservedObject var stats: StatsStore
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(spacing: 8) {
            header
            if accounts.accounts.isEmpty {
                VStack(spacing: 4) {
                    Text("No accounts yet.").foregroundStyle(.secondary)
                    Link("Set up Tokki", destination: SETUP_GUIDE_URL)
                }
                .font(.system(size: 11)).padding(.vertical, 8)
            }
            ForEach(accounts.accounts) { account in
                AccountCard(account: account, state: store.states[account.id], stats: stats)
            }
        }
        .padding(10)
        .frame(width: 264)
        .background(VibrancyBackground().ignoresSafeArea())
        .task { await refreshAll() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            Task { await refreshAll() }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            HStack(spacing: 5) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 16, height: 16)
                Text("Tokki").font(.system(size: 12.5, weight: .bold, design: .rounded))
                if Demo.isEnabled {
                    Text("Demo")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(AccentColor.butter.color, in: Capsule())
                        .foregroundStyle(INK)
                        .help("Sample data, not your real usage")
                }
            }
            if let updated = store.lastUpdated {
                Text(updated.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 10)).foregroundStyle(.tertiary).monospacedDigit()
            }
            Spacer()
            if store.isRefreshing {
                ProgressView().controlSize(.mini).frame(width: 12)
            } else {
                iconButton("arrow.clockwise", label: "Refresh") { Task { await store.refresh() } }
            }
            iconButton("gearshape", label: "Settings") { open(.accounts) }
            iconButton("power", label: "Quit Tokki") { NSApp.terminate(nil) }
        }
        .padding(.horizontal, 2)
        .frame(height: 18)
    }

    private func refreshAll() async {
        async let limits: Void = store.refresh()
        async let history: Void = stats.load(accounts.accounts)
        _ = await (limits, history)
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
