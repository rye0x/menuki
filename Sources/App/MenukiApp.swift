import SwiftUI

/// Tests compile every source with -D TESTING and bring their own entry point.
#if !TESTING
@main
struct MenukiApp: App {
    @StateObject private var accounts: AccountsStore
    @StateObject private var usage: UsageStore
    @StateObject private var stats: StatsStore
    @AppStorage(MENU_BAR_METRIC_KEY) private var menuBarMetric = MenuBarMetric.weekly
    @AppStorage(MENU_BAR_STYLE_KEY) private var menuBarStyle = MenuBarStyle.compactStacked
    @AppStorage(THEME_KEY) private var theme = Theme.menuki

    init() {
        if !Demo.isEnabled {
            importTokkiSettings(UserDefaults.standard.persistentDomain(forName: TOKKI_PREFERENCES_DOMAIN), into: .standard)
        }
        AppearanceMode.current.apply()
        Notifier.shared.start()
        startNotices()
        let accounts = AccountsStore()
        let usage = UsageStore(accounts: accounts)
        usage.startAutoRefresh()
        // A week of history can be a gigabyte: read it now, so it's there when the panel first opens.
        let stats = StatsStore()
        Task { await stats.load(accounts.shownAccounts) }
        _stats = StateObject(wrappedValue: stats)
        _accounts = StateObject(wrappedValue: accounts)
        _usage = StateObject(wrappedValue: usage)
    }

    var body: some Scene {
        MenuBarExtra {
            UsagePanel(store: usage, accounts: accounts, stats: stats)
        } label: {
            MenuBarLabel(store: usage, style: menuBarStyle, metric: menuBarMetric, theme: theme)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(accounts: accounts, usage: usage, stats: stats)
        }
    }
}
#endif
