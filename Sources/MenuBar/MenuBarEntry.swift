import Foundation

/// One account as the menu bar draws it.
struct MenuBarEntry: Identifiable {
    let account: AccountConfig
    let state: AccountState?
    /// Text styles always lead with the label, so each number says whose it is.
    let showsLabel: Bool
    /// Another shown account uses the same service, so its logo alone can't tell them apart.
    let showsLabelWithLogo: Bool

    var id: AccountConfig.ID { account.id }

    @MainActor static func all(from store: UsageStore) -> [MenuBarEntry] {
        all(accounts: store.accounts.accounts, states: store.states)
    }

    static func all(accounts: [AccountConfig], states: [AccountConfig.ID: AccountState]) -> [MenuBarEntry] {
        let shown = accounts.filter(\.isShown)
        return shown.map { account in
            let hasLabel = !account.menuLabel.isEmpty
            let sameService = shown.filter { $0.provider == account.provider }.count
            return MenuBarEntry(account: account, state: states[account.id],
                                showsLabel: hasLabel,
                                showsLabelWithLogo: hasLabel && sameService > 1)
        }
    }

    /// The entry closest to a limit, so one number can stand for every account. Entries without data lose.
    static func nearestToLimit(_ entries: [MenuBarEntry], metric: MenuBarMetric) -> MenuBarEntry? {
        entries.max { ($0.state?.percent(for: metric) ?? -1) < ($1.state?.percent(for: metric) ?? -1) }
    }
}
