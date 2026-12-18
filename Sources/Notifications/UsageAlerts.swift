import Foundation

/// Something worth telling the user about one limit window, found by comparing two fetches.
struct UsageAlert: Equatable {
    enum Kind: Equatable { case nearing, reached, reset }

    let kind: Kind
    let windowTitle: String
    let percent: Double
    let resetsAt: Date?
}

/// Alerts fire only when a window crosses a line between two fetches, so each crossing notifies once
/// and the first fetch after launch, or after a login changes, never does.
func usageAlerts(from old: [UsageWindow], to new: [UsageWindow], preferences: NotificationPreferences) -> [UsageAlert] {
    let previous = Dictionary(old.map { ($0.id, $0.percent) }, uniquingKeysWith: { first, _ in first })
    return new.compactMap { window in
        guard let before = previous[window.id],
              let kind = crossing(from: before, to: window.percent, preferences: preferences) else { return nil }
        return UsageAlert(kind: kind, windowTitle: window.title, percent: window.percent, resetsAt: window.resetsAt)
    }
}

private func crossing(from before: Double, to now: Double, preferences: NotificationPreferences) -> UsageAlert.Kind? {
    let warnAt = Double(preferences.warnAtPercent)
    if now >= LIMIT_PERCENT && before < LIMIT_PERCENT { return .reached }
    if now >= warnAt && before < warnAt { return .nearing }
    if preferences.notifiesResets && before >= warnAt && now < warnAt { return .reset }
    return nil
}

let LIMIT_PERCENT = 100.0

/// The notification's text, for example "Work: 91% of Current week used" / "Resets Fri 9 AM".
func alertText(_ alert: UsageAlert, accountName: String) -> (title: String, body: String) {
    let percent = percentText(alert.percent)
    switch alert.kind {
    case .reached:
        return ("\(accountName): \(alert.windowTitle) limit reached", resetSentence(alert.resetsAt) ?? "You've used \(percent).")
    case .nearing:
        return ("\(accountName): \(percent) of \(alert.windowTitle) used", resetSentence(alert.resetsAt) ?? "Pace yourself.")
    case .reset:
        return ("\(accountName): \(alert.windowTitle) reset", "You're back to \(percent) used.")
    }
}

private func resetSentence(_ date: Date?) -> String? {
    guard let date, date > .now else { return nil }
    return "Resets \(date.formatted(.dateTime.weekday(.abbreviated).hour().minute()))."
}
