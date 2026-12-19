import SwiftUI

/// Tests compile every source with -D TESTING and bring their own entry point.
#if !TESTING
@main
struct MenukiApp: App {
    @StateObject private var accounts: AccountsStore
    @StateObject private var usage: UsageStore
    @StateObject private var stats = StatsStore()
    @StateObject private var appearance = MenuBarAppearance()
    @AppStorage(MENU_BAR_METRIC_KEY) private var menuBarMetric = MenuBarMetric.weekly
    @AppStorage(MENU_BAR_STYLE_KEY) private var menuBarStyle = MenuBarStyle.compactStacked
    @AppStorage(THEME_KEY) private var theme = Theme.menuki

    init() {
        if !Demo.isEnabled {
            importTokkiSettings(UserDefaults.standard.persistentDomain(forName: TOKKI_PREFERENCES_DOMAIN), into: .standard)
        }
        AppearanceMode.current.apply()
        Notifier.shared.start()
        let accounts = AccountsStore()
        let usage = UsageStore(accounts: accounts)
        usage.startAutoRefresh()
        _accounts = StateObject(wrappedValue: accounts)
        _usage = StateObject(wrappedValue: usage)
    }

    var body: some Scene {
        MenuBarExtra {
            UsagePanel(store: usage, accounts: accounts, stats: stats)
        } label: {
            MenuBarLabel(store: usage, appearance: appearance, style: menuBarStyle, metric: menuBarMetric, theme: theme)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(accounts: accounts, usage: usage, stats: stats)
        }
    }
}
#endif
