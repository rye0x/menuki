import SwiftUI

#if !SNAPSHOT
@main
struct TokkiApp: App {
    @StateObject private var accounts: AccountsStore
    @StateObject private var usage: UsageStore
    @AppStorage(MENU_BAR_METRIC_KEY) private var menuBarMetric = MenuBarMetric.weekly

    init() {
        let accounts = AccountsStore()
        let usage = UsageStore(accounts: accounts)
        usage.startAutoRefresh()
        _accounts = StateObject(wrappedValue: accounts)
        _usage = StateObject(wrappedValue: usage)
    }

    var body: some Scene {
        MenuBarExtra {
            UsagePanel(store: usage, accounts: accounts)
        } label: {
            let title = usage.menuTitle(showing: menuBarMetric)
            Text(title.isEmpty ? "Tokki" : title).monospacedDigit()
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(accounts: accounts)
        }
    }
}
#endif
