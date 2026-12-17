import Combine
import SwiftUI

let DEFAULT_REFRESH_MINUTES = 30

/// Opening the panel refetches unless the data is younger than this.
let MIN_FETCH_GAP: TimeInterval = 60
let BASE_BACKOFF: TimeInterval = 300
let MAX_BACKOFF: TimeInterval = 3600

@MainActor
final class UsageStore: ObservableObject {
    @Published var states: [AccountConfig.ID: AccountState] = [:]
    @Published var isRefreshing = false
    let accounts: AccountsStore
    private var accountsObserver: AnyCancellable?

    init(accounts: AccountsStore) {
        self.accounts = accounts
        accountsObserver = accounts.$accounts
            .dropFirst()
            .debounce(for: .seconds(1), scheduler: RunLoop.main)
            .sink { [weak self] _ in Task { await self?.refresh() } }
    }

    func startAutoRefresh() {
        Task {
            while !Task.isCancelled {
                await refresh()
                let minutes = UserDefaults.standard.object(forKey: "refreshMinutes") as? Int ?? DEFAULT_REFRESH_MINUTES
                try? await Task.sleep(for: .seconds(minutes * 60))
            }
        }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        if Demo.isEnabled { return await pretendRefresh() }
        dropStaleStates()
        let due = accounts.accounts.filter { isDue(states[$0.id]) }
        guard !due.isEmpty else { return }
        isRefreshing = true
        await withTaskGroup(of: (AccountConfig, FetchResult).self) { group in
            for account in due {
                group.addTask { (account, await fetchUsage(for: account)) }
            }
            for await (account, result) in group { apply(result, to: account) }
        }
        isRefreshing = false
    }

    private func pretendRefresh() async {
        isRefreshing = true
        try? await Task.sleep(for: .milliseconds(700))
        states = Demo.states(for: accounts.accounts)
        isRefreshing = false
    }

    /// Forget data for removed accounts, and for accounts now pointing at a different login.
    private func dropStaleStates() {
        let logins = Dictionary(uniqueKeysWithValues: accounts.accounts.map { ($0.id, $0.loginID) })
        states = states.filter { id, state in logins[id] == state.loginID }
    }

    private func isDue(_ state: AccountState?) -> Bool {
        guard let state else { return true }
        guard Date.now >= state.nextFetchAllowed else { return false }
        guard let fetchedAt = state.fetchedAt else { return true }
        return Date.now.timeIntervalSince(fetchedAt) >= MIN_FETCH_GAP
    }

    private func apply(_ result: FetchResult, to account: AccountConfig) {
        var state = states[account.id] ?? AccountState(loginID: account.loginID)
        switch result {
        case .success(let plan, let windows):
            state = AccountState(loginID: account.loginID, plan: plan, windows: windows, fetchedAt: .now)
        case .rateLimited(let retryAfter):
            state.rateLimitStreak += 1
            let backoff = min(BASE_BACKOFF * pow(2, Double(state.rateLimitStreak - 1)), MAX_BACKOFF)
            state.nextFetchAllowed = .now.addingTimeInterval(max(retryAfter ?? 0, backoff))
            state.problem = "Rate limited. Retrying at \(state.nextFetchAllowed.formatted(date: .omitted, time: .shortened))."
        case .failure(let message):
            state.problem = message
            state.nextFetchAllowed = .now.addingTimeInterval(MIN_FETCH_GAP)
        }
        states[account.id] = state
    }

    var lastUpdated: Date? { states.values.compactMap(\.fetchedAt).min() }

    func menuTitle(showing metric: MenuBarMetric) -> String {
        accounts.accounts.filter(\.showsInMenuBar).map { account in
            let value = states[account.id]?.percent(for: metric).map { "\(Int($0.rounded()))%" } ?? "–"
            return account.menuLabel.isEmpty ? value : "\(account.menuLabel)\u{2009}\(value)"
        }.joined(separator: " ")
    }
}
