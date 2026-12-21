import SwiftUI

/// Opening the panel again within this long reuses the last numbers instead of rereading history.
let STATS_MAX_AGE: TimeInterval = 60

@MainActor
final class StatsStore: ObservableObject {
    @Published private(set) var stats: [AccountConfig.ID: UsageStats] = [:]
    @Published private(set) var loading: Set<AccountConfig.ID> = []
    private let readers: [Provider: HistoryReader] = [
        .claudeCode: HistoryReader(subfolders: CLAUDE_HISTORY_SUBFOLDERS) { _ in ClaudeTranscriptParser() },
        .codex: HistoryReader(subfolders: CODEX_HISTORY_SUBFOLDERS) { CodexSessionParser(url: $0) },
    ]

    /// `force` rereads history even when the last numbers are recent, for the Refresh buttons.
    func load(_ accounts: [AccountConfig], force: Bool = false) async {
        await withTaskGroup(of: Void.self) { group in
            for account in accounts { group.addTask { await self.load(account, force: force) } }
        }
    }

    func load(_ account: AccountConfig, force: Bool = false) async {
        guard !loading.contains(account.id), force || isStale(stats[account.id]), let reader = readers[account.provider] else { return }
        if Demo.isEnabled { stats[account.id] = Demo.stats(for: account); return }
        loading.insert(account.id)
        let days = recentDays()
        let replies = await reader.replies(in: account.folderURL, since: days[0])
        stats[account.id] = summarize(replies, days: days)
        loading.remove(account.id)
    }

    private func isStale(_ stats: UsageStats?) -> Bool {
        guard let stats else { return true }
        return Date.now.timeIntervalSince(stats.computedAt) >= STATS_MAX_AGE
    }
}
