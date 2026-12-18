import Foundation

let STATS_DAYS = 7

struct DailyTokens: Identifiable {
    let day: Date
    let tokens: Int
    var id: Date { day }
}

struct ModelUsage: Identifiable {
    let model: String
    let tokens: Int
    let cost: Double?
    var id: String { model }
}

/// One account's model activity over the last `STATS_DAYS` days, from the tool's local history.
struct UsageStats {
    let days: [DailyTokens]
    let models: [ModelUsage]
    let replyCount: Int
    let sessionCount: Int
    /// USD at API list prices, for the replies whose model has a known price.
    let estimatedCost: Double
    /// Tokens from models with no known price, left out of `estimatedCost`.
    let unpricedTokens: Int
    var computedAt = Date.now

    var totalTokens: Int { days.reduce(0) { $0 + $1.tokens } }
    var activeDays: Int { days.filter { $0.tokens > 0 }.count }
    var favoriteModel: String? { models.first?.model }
    var hasCost: Bool { unpricedTokens < totalTokens }
}

/// Replies outside `days` (older, or dated in the future by a skewed clock) are left out of every total,
/// so the daily chart and the per-model figures always add up to the same week.
func summarize(_ allReplies: [ReplyRecord], days: [Date]) -> UsageStats {
    let calendar = Calendar.current
    let window = Set(days)
    let replies = allReplies.filter { window.contains(calendar.startOfDay(for: $0.timestamp)) }
    let tokensByDay = Dictionary(grouping: replies) { calendar.startOfDay(for: $0.timestamp) }
        .mapValues { $0.reduce(0) { $0 + $1.tokens.total } }
    let models = Dictionary(grouping: replies, by: \.model)
        .map { model, replies in ModelUsage(model: model, tokens: replies.reduce(0) { $0 + $1.tokens.total },
                                            cost: totalCost(replies)) }
        .sorted { ($0.tokens, $1.model) > ($1.tokens, $0.model) }
    return UsageStats(days: days.map { DailyTokens(day: $0, tokens: tokensByDay[$0] ?? 0) },
                      models: models,
                      replyCount: replies.count,
                      sessionCount: Set(replies.map(\.sessionID)).count,
                      estimatedCost: models.compactMap(\.cost).reduce(0, +),
                      unpricedTokens: models.filter { $0.cost == nil }.reduce(0) { $0 + $1.tokens })
}

/// Total cost of replies from one model, or nil when that model has no known price.
private func totalCost(_ replies: [ReplyRecord]) -> Double? {
    let costs = replies.map(estimatedCost)
    guard !costs.contains(where: { $0 == nil }) else { return nil }
    return costs.compactMap { $0 }.reduce(0, +)
}

/// Today and the days before it, oldest first, each at the start of the day.
func recentDays(_ count: Int = STATS_DAYS, until now: Date = .now) -> [Date] {
    let calendar = Calendar.current
    let today = calendar.startOfDay(for: now)
    return (0..<count).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
}
