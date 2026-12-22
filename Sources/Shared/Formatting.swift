import Foundation

func percentText(_ percent: Double?) -> String {
    percent.map { "\(Int($0.rounded()))%" } ?? "–"
}

/// Reset time short enough for the menu bar: "4d", "2h 14m", "9m".
func compactResetText(_ date: Date?) -> String? {
    guard let date else { return nil }
    let days = Int(date.timeIntervalSinceNow) / 86_400
    return days >= 1 ? "\(days)d" : shortResetText(date)
}

func shortResetText(_ date: Date?) -> String? {
    guard let date else { return nil }
    let seconds = Int(date.timeIntervalSinceNow)
    guard seconds > 0 else { return "now" }
    guard seconds >= 60 else { return "<1m" }
    // A weekday alone would point at the wrong week.
    if seconds >= 7 * 86_400 { return date.formatted(.dateTime.month(.abbreviated).day()) }
    if seconds >= 86_400 { return date.formatted(.dateTime.weekday(.abbreviated).hour()) }
    let hours = seconds / 3600, minutes = (seconds % 3600) / 60
    return hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
}

/// "claude-opus-4-5-20251101" → "Opus 4.5".
func modelDisplayName(_ id: String) -> String {
    guard id.hasPrefix("claude-") else { return id.replacingOccurrences(of: "gpt-", with: "GPT-") }
    var parts = id.split(separator: "-").map(String.init)
    parts.removeFirst()
    if let last = parts.last, last.count == 8, Int(last) != nil { parts.removeLast() }
    guard let family = parts.first else { return id }
    let version = parts.dropFirst().joined(separator: ".")
    return version.isEmpty ? family.capitalized : "\(family.capitalized) \(version)"
}

/// Dollars to the cent under $100, whole dollars above.
func usdText(_ amount: Double, locale: Locale = .current) -> String {
    amount.formatted(.currency(code: "USD").presentation(.narrow).locale(locale)
        .precision(.fractionLength(amount >= LARGE_AMOUNT_USD ? 0 : 2)))
}

let LARGE_AMOUNT_USD = 100.0

func compactTokens(_ tokens: Int, locale: Locale = .current) -> String {
    tokens.formatted(.number.notation(.compactName).precision(.fractionLength(0...1)).locale(locale))
}

func parseDate(_ value: Any?) -> Date? {
    guard let text = value as? String else { return nil }
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = formatter.date(from: text) { return date }
    formatter.formatOptions = [.withInternetDateTime]
    return formatter.date(from: text)
}

/// A limit's name, shortened for the panel: "Current week (Opus)" reads "Week · Opus".
/// Every limit shown is the current one, so "Current" adds nothing there. Notifications keep the full name.
func panelLimitTitle(_ title: String) -> String {
    var name = title.hasPrefix("Current ") ? String(title.dropFirst("Current ".count)) : title
    name = name.prefix(1).uppercased() + name.dropFirst()
    if name.hasSuffix(")"), let open = name.lastIndex(of: "("), open > name.startIndex {
        let detail = name[name.index(after: open)..<name.index(before: name.endIndex)]
        name = name[..<open].trimmingCharacters(in: .whitespaces) + " · " + detail
    }
    return name
}
