import Foundation

/// `open Tokki.app --args --demo` shows sample accounts and usage: for screenshots and recordings.
/// Nothing is read from the Keychain or saved.
enum Demo {
    static let isEnabled = CommandLine.arguments.contains("--demo")

    static let accounts = [
        AccountConfig(name: "Personal", menuLabel: "P", configDir: "~/.claude-personal", accent: .sky),
        AccountConfig(name: "Work", menuLabel: "W", accent: .sage),
    ]

    static let folders = [
        ClaudeFolder(configDir: "", email: "you@work.example"),
        ClaudeFolder(configDir: "~/.claude-personal", email: "you@example.com"),
    ]

    static func states(for accounts: [AccountConfig]) -> [AccountConfig.ID: AccountState] {
        let session = Date.now.addingTimeInterval(2 * 3600 + 14 * 60)
        let week = Date.now.addingTimeInterval(4 * 86_400)
        let usage: [[(String, Double, Date)]] = [
            [("five_hour", 24, session), ("seven_day", 61, week), ("seven_day_opus", 92, week)],
            [("five_hour", 42, session), ("seven_day", 78, week)],
        ]
        let plans = ["max", "team"]
        var states: [AccountConfig.ID: AccountState] = [:]
        for (index, account) in accounts.enumerated() where index < usage.count {
            states[account.id] = AccountState(
                keychainService: account.keychainService,
                plan: plans[index],
                windows: usage[index].map { UsageWindow(id: $0.0, percent: $0.1, resetsAt: $0.2) },
                fetchedAt: .now)
        }
        return states
    }
}
