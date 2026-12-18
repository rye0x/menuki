import Foundation
import Testing

private func account(_ name: String, label: String, provider: Provider = .claudeCode, shown: Bool = true) -> AccountConfig {
    var account = AccountConfig(name: name, menuLabel: label, provider: provider, accent: .butter)
    account.isShown = shown
    return account
}

private func state(session: Double? = nil, week: Double? = nil, other: Double? = nil) -> AccountState {
    var windows: [UsageWindow] = []
    if let session { windows.append(UsageWindow(id: "s", kind: .session, title: "Session", percent: session, resetsAt: nil)) }
    if let week { windows.append(UsageWindow(id: "w", kind: .weekly, title: "Week", percent: week, resetsAt: nil)) }
    if let other { windows.append(UsageWindow(id: "o", kind: .other, title: "Opus", percent: other, resetsAt: nil)) }
    return AccountState(loginID: "x", windows: windows)
}

@Suite("Menu bar entries")
struct MenuBarEntryTests {
    @Test("Hidden accounts are left out")
    func hiddenAccounts() {
        let entries = MenuBarEntry.all(accounts: [account("A", label: "A"), account("B", label: "B", shown: false)], states: [:])
        #expect(entries.map(\.account.name) == ["A"])
    }

    @Test("Text styles show any non-empty label")
    func textLabels() {
        let entries = MenuBarEntry.all(accounts: [account("A", label: "P"), account("B", label: "")], states: [:])
        #expect(entries.map(\.showsLabel) == [true, false])
    }

    @Test("Logo styles add the label only when two shown accounts share a service")
    func logoLabels() {
        let entries = MenuBarEntry.all(accounts: [
            account("Personal", label: "P"), account("Work", label: "W"),
            account("ChatGPT", label: "G", provider: .codex), account("Hidden", label: "H", provider: .codex, shown: false),
        ], states: [:])
        #expect(entries.map(\.showsLabelWithLogo) == [true, true, false])
    }

    @Test("The entry nearest a limit wins; accounts without data never do")
    func nearestToLimit() throws {
        let a = account("A", label: "A"), b = account("B", label: "B"), c = account("C", label: "C")
        let entries = MenuBarEntry.all(accounts: [a, b, c], states: [a.id: state(session: 10, week: 80), b.id: state(session: 90, week: 20)])
        #expect(MenuBarEntry.nearestToLimit(entries, metric: .weekly)?.account.name == "A")
        #expect(MenuBarEntry.nearestToLimit(entries, metric: .session)?.account.name == "B")
        #expect(MenuBarEntry.nearestToLimit([], metric: .weekly) == nil)
        let onlyEmpty = MenuBarEntry.all(accounts: [c], states: [:])
        #expect(MenuBarEntry.nearestToLimit(onlyEmpty, metric: .weekly)?.account.name == "C")
    }
}

@Suite("Usage windows")
struct AccountStateTests {
    @Test("Week and session are found by kind; closest to limit looks at every window")
    func windowForMetric() {
        let full = state(session: 24, week: 61, other: 92)
        #expect(full.percent(for: .session) == 24)
        #expect(full.percent(for: .weekly) == 61)
        #expect(full.percent(for: .highest) == 92)
    }

    @Test("A missing window gives no value")
    func missingWindows() {
        #expect(state(session: 5).percent(for: .weekly) == nil)
        #expect(state().percent(for: .highest) == nil)
    }

    @Test("Used share is clamped to 0...1", arguments: [(-5.0, 0.0), (0, 0), (37, 0.37), (100, 1), (150, 1)])
    func usedShare(percent: Double, fraction: Double) {
        #expect(usedFraction(UsageWindow(id: "x", kind: .weekly, title: "", percent: percent, resetsAt: nil)) == fraction)
    }

    @Test("Warning colors start at 75% and 90%")
    func warningThresholds() {
        #expect(warningColor(nil) == nil)
        #expect(warningColor(74.9) == nil)
        #expect(warningColor(75) == WARN)
        #expect(warningColor(89.9) == WARN)
        #expect(warningColor(90) == DANGER)
    }
}

@Suite("Menu bar styles")
struct MenuBarStyleTests {
    @Test("Compact stacked is the default and first")
    func defaultStyle() {
        #expect(MenuBarStyle.allCases.first == .compactStacked)
        #expect(MenuBarStyle.allCases.count == 11)
    }

    @Test("Exactly the single-limit styles use the Shows setting")
    func usesMetric() {
        #expect(Set(MenuBarStyle.allCases.filter(\.usesMetric)) == [.labelPercent, .iconPercent, .percentReset, .battery, .summary])
    }

    @Test("Every style has a title and a description, and titles are unique")
    func labels() {
        #expect(MenuBarStyle.allCases.allSatisfy { !$0.title.isEmpty && !$0.detail.isEmpty })
        #expect(Set(MenuBarStyle.allCases.map(\.title)).count == MenuBarStyle.allCases.count)
    }
}
