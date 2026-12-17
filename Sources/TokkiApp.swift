import SwiftUI

#if !SNAPSHOT
@main
struct TokkiApp: App {
    @StateObject private var accounts: AccountsStore
    @StateObject private var usage: UsageStore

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
            Image(systemName: "gauge.with.dots.needle.67percent")
            if !usage.menuTitle.isEmpty {
                Text(usage.menuTitle).monospacedDigit()
            }
        }
        .menuBarExtraStyle(.window)

        Settings {
            SettingsView(accounts: accounts)
        }
    }
}
#endif
