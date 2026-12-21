import SwiftUI

let STATS_TOP_MODELS = 3
/// The gap between stat tiles, so a long favorite model's name ("Opus 5.5") doesn't touch the sessions count.
let STAT_TILE_SPACING: CGFloat = 8

/// The week in detail, shown when hovering the stats row: daily chart, totals, and top models with cost.
struct StatsDetail: View {
    let stats: UsageStats
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            DailyChart(days: stats.days, tint: tint)
            HStack(alignment: .top, spacing: STAT_TILE_SPACING) {
                StatTile(title: "Favorite", value: stats.favoriteModel.map(modelDisplayName) ?? "–")
                    .fixedSize(horizontal: true, vertical: false)
                StatTile(title: "Sessions", value: "\(stats.sessionCount)")
                StatTile(title: "Replies", value: compactTokens(stats.replyCount))
                StatTile(title: "Active", value: "\(stats.activeDays)/\(STATS_DAYS)d")
            }
            ModelBreakdown(models: Array(stats.models.prefix(STATS_TOP_MODELS)), total: stats.totalTokens, tint: tint)
            Text(footnote).font(.system(size: 9.5)).foregroundStyle(.tertiary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 2)
    }

    private var footnote: String {
        guard stats.hasCost else { return "No price list for these models yet, so only tokens are shown." }
        let unpriced = stats.unpricedTokens > 0 ? " Models without a known price are left out." : ""
        return "Cost is an estimate at API list prices, not what your plan charges.\(unpriced)"
    }
}

struct StatTile: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(.system(size: 9.5)).foregroundStyle(.secondary).lineLimit(1)
            Text(value).font(.system(size: 11.5, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
