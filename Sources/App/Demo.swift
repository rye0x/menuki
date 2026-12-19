import Foundation

/// `open Menuki.app --args --demo` shows sample accounts and usage: for screenshots and recordings.
/// Nothing is read from the Keychain or disk, and nothing is saved.
enum Demo {
    static let isEnabled = CommandLine.arguments.contains("--demo")
    /// Recordings post this to open (object: true) or close (false) the first account's stats popover,
    /// since a scripted recording has no real pointer to hover with. Ignored outside demo mode.
    static let SHOW_STATS = Notification.Name("MenukiDemoShowStats")

    static let accounts = [
        AccountConfig(name: "Personal", menuLabel: "P", configDir: "~/.claude-personal", accent: .sky),
        AccountConfig(name: "Work", menuLabel: "W", accent: .sage),
        AccountConfig(name: "ChatGPT", menuLabel: "G", provider: .codex, accent: .lavender),
    ]

    static let folders = [
        LoginFolder(provider: .claudeCode, configDir: "", email: "you@work.example"),
        LoginFolder(provider: .claudeCode, configDir: "~/.claude-personal", email: "you@example.com"),
        LoginFolder(provider: .codex, configDir: "", email: "you@example.com"),
    ]

    private static let SAMPLE_DAILY_MILLIONS = [182.0, 240, 96, 0, 310, 275, 140]

    /// Sample stats: a busy week, smaller for every account after the first.
    static func stats(for account: AccountConfig) -> UsageStats {
        let index = accounts.firstIndex { $0.id == account.id } ?? 0
        let scale = 1.0 / Double(index + 1)
        let tokens = SAMPLE_DAILY_MILLIONS.map { Int($0 * scale * 1_000_000) }
        let total = tokens.reduce(0, +)
        let models = account.provider == .codex
            ? [ModelUsage(model: "gpt-6.3-astra", tokens: total, cost: nil)]
            : [ModelUsage(model: "claude-opus-5-5", tokens: total * 6 / 10, cost: 212.40 * scale),
               ModelUsage(model: "claude-sonnet-5-5", tokens: total * 3 / 10, cost: 48.10 * scale),
               ModelUsage(model: "claude-haiku-5-5", tokens: total / 10, cost: 0.92 * scale)]
        return UsageStats(days: zip(recentDays(), tokens).map { DailyTokens(day: $0, tokens: $1) },
                          models: models,
                          replyCount: Int(2_840 * scale), sessionCount: Int(31 * scale),
                          estimatedCost: models.compactMap(\.cost).reduce(0, +),
                          unpricedTokens: models.filter { $0.cost == nil }.reduce(0) { $0 + $1.tokens })
    }

    static func states(for accounts: [AccountConfig]) -> [AccountConfig.ID: AccountState] {
        let session = Date.now.addingTimeInterval(2 * 3600 + 14 * 60)
        let week = Date.now.addingTimeInterval(4 * 86_400)
        let windows: [[UsageWindow]] = [
            [UsageWindow(id: "five_hour", kind: .session, title: "Current session", percent: 24, resetsAt: session),
             UsageWindow(id: "seven_day", kind: .weekly, title: "Current week", percent: 61, resetsAt: week),
             UsageWindow(id: "seven_day_opus", kind: .other, title: "Current week (Opus)", percent: 92, resetsAt: week)],
            [UsageWindow(id: "five_hour", kind: .session, title: "Current session", percent: 42, resetsAt: session),
             UsageWindow(id: "seven_day", kind: .weekly, title: "Current week", percent: 78, resetsAt: week)],
            [UsageWindow(id: "primary", kind: .session, title: "Current session", percent: 12, resetsAt: session),
             UsageWindow(id: "secondary", kind: .weekly, title: "Current week", percent: 35, resetsAt: week)],
        ]
        let plans = ["max", "team", "plus"]
        var states: [AccountConfig.ID: AccountState] = [:]
        for (index, account) in accounts.enumerated() where index < windows.count {
            states[account.id] = AccountState(loginID: account.loginID, plan: plans[index],
                                              windows: windows[index], fetchedAt: .now)
        }
        return states
    }
}
