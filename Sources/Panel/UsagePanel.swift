import SwiftUI

struct UsagePanel: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var accounts: AccountsStore
    @ObservedObject var stats: StatsStore
    @ObservedObject private var updates = UpdateChecker.shared
    @Environment(\.openSettings) private var openSettings
    /// Account colors come from the theme, so the panel is rebuilt when it changes.
    @AppStorage(THEME_KEY) private var theme = Theme.menuki
    @State private var listHeight: CGFloat = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if updates.newerRelease != nil { UpdateBanner(updates: updates) }
            if accounts.accounts.isEmpty {
                PanelDivider()
                notice("No accounts yet.") {
                    Button("Set Up Menuki") {
                        accounts.showsLoginSetup = true
                        open(.accounts)
                    }
                    .buttonStyle(.link)
                }
            } else if accounts.shownAccounts.isEmpty {
                PanelDivider()
                notice("All accounts are hidden.") {
                    Button("Show Accounts in Settings") { open(.accounts) }.buttonStyle(.link)
                }
            }
            if !accounts.shownAccounts.isEmpty { accountList }
        }
        .id(theme)
        .padding(PANEL_PADDING)
        .frame(width: PANEL_WIDTH)
        .foregroundStyle(PANEL_TEXT.primary, PANEL_TEXT.secondary, PANEL_TEXT.tertiary)
        .background(PanelGlass())
        .background(PanelPlacement())
        .task { await refreshAll() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            Task { await refreshAll() }
        }
    }

    /// The accounts, scrolling once they would make the panel taller than most of the screen.
    private var accountList: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(accounts.shownAccounts) { account in
                    PanelDivider()
                    AccountSection(account: account, state: store.states[account.id], stats: stats) {
                        accounts.accountToReveal = account.id
                        open(.accounts)
                    }
                        .padding(.vertical, 4)
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { listHeight = $0 }
        }
        .frame(height: min(listHeight, maxListHeight))
        .scrollDisabled(listHeight <= maxListHeight)
        .scrollIndicators(listHeight > maxListHeight ? .automatic : .never)
    }

    /// The panel stops growing at 80% of the screen's usable height; the header takes the rest of its share.
    private var maxListHeight: CGFloat {
        (NSScreen.main?.visibleFrame.height ?? 800) * PANEL_MAX_SCREEN_SHARE - 40
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 16, height: 16)
            Text("Menuki").font(.system(size: 13, weight: .semibold))
            if Demo.isEnabled {
                Text("Demo")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6).padding(.vertical, 1.5)
                    .background(.white.opacity(0.12), in: Capsule())
                    .help("Sample data, not your real usage")
            }
            Spacer()
            if store.isRefreshing {
                ProgressView().controlSize(.mini).frame(width: 22, height: 22)
            } else {
                iconButton("arrow.clockwise", label: "Refresh", key: "r") { Task { await refreshAll(force: true) } }
            }
            iconButton("gearshape", label: "Settings", key: ",") { open(.accounts) }
            iconButton("power", label: "Quit Menuki", key: "q") { NSApp.terminate(nil) }
        }
        .padding(.leading, PANEL_ROW_INSET).padding(.trailing, 2)
        .frame(height: 30)
    }

    /// A header icon with its keyboard shortcut, named in the tooltip.
    private func iconButton(_ symbol: String, label: String, key: Character, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11.5, weight: .medium))
        }
        .buttonStyle(GlassIconButtonStyle())
        .keyboardShortcut(KeyEquivalent(key))
        .help("\(label) (⌘\(key == "," ? "," : String(key).uppercased()))")
        .accessibilityLabel(label)
    }

    private func notice(_ text: String, @ViewBuilder action: () -> some View) -> some View {
        VStack(spacing: 4) {
            Text(text).foregroundStyle(.secondary)
            action()
        }
        .font(.system(size: 12))
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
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
}

/// Shown under the header when GitHub has a newer Menuki: a menu row, like the rest of the panel.
/// A newer Menuki, with the next step: download it, or open the installer once it's in Downloads.
struct UpdateBanner: View {
    @ObservedObject var updates: UpdateChecker

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "arrow.down.circle.fill").foregroundStyle(themeAccent)
            Text("Menuki \(updates.newerRelease?.version ?? "") is available")
            Spacer(minLength: 4)
            action.fontWeight(.medium)
        }
        .font(.system(size: 12))
        .padding(.horizontal, PANEL_ROW_INSET)
        .frame(height: PANEL_ROW_HEIGHT)
    }

    @ViewBuilder private var action: some View {
        switch updates.status {
        case .downloading: ProgressView().controlSize(.mini)
        case .downloaded: Button("Install") { updates.openInstaller() }.buttonStyle(.link)
        default: Button("Download") { Task { await updates.download() } }.buttonStyle(.link)
        }
    }
}

/// The thin line between groups, as in macOS menus.
struct PanelDivider: View {
    var body: some View {
        Rectangle().fill(.white.opacity(0.12)).frame(height: 1)
            .padding(.horizontal, PANEL_ROW_INSET).padding(.vertical, 4)
    }
}

/// Fits the longest limit row ("Week · Opus", its reset time and percentage) with room to spare,
/// in the range of the macOS menus.
let PANEL_WIDTH: CGFloat = 248
let PANEL_MAX_SCREEN_SHARE: CGFloat = 0.8
