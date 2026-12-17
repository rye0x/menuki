import SwiftUI

#if !SNAPSHOT
@main
struct TokkiApp: App {
    @StateObject private var accounts: AccountsStore
    @StateObject private var usage: UsageStore
    @StateObject private var stats = StatsStore()
    @StateObject private var appearance = MenuBarAppearance()
    @AppStorage(MENU_BAR_METRIC_KEY) private var menuBarMetric = MenuBarMetric.weekly
    @AppStorage(MENU_BAR_STYLE_KEY) private var menuBarStyle = MenuBarStyle.compactStacked

    init() {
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
            MenuBarLabel(store: usage, appearance: appearance, style: menuBarStyle, metric: menuBarMetric)
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(accounts: accounts, usage: usage)
        }
    }
}
#endif
