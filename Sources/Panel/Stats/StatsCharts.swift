import SwiftUI

let STATS_CHART_HEIGHT: CGFloat = 36
let STATS_BAR_RADIUS: CGFloat = 2.5
let MODEL_NAME_WIDTH: CGFloat = 70
let MODEL_COST_WIDTH: CGFloat = 46

struct DailyChart: View {
    let days: [DailyTokens]
    let tint: Color

    private var peak: Int { max(days.map(\.tokens).max() ?? 0, 1) }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ForEach(days) { day in
                VStack(spacing: 3) {
                    RoundedRectangle(cornerRadius: STATS_BAR_RADIUS, style: .continuous)
                        .fill(day.tokens > 0 ? tint : .primary.opacity(0.1))
                        .frame(height: max(3, STATS_CHART_HEIGHT * CGFloat(day.tokens) / CGFloat(peak)))
                        .frame(height: STATS_CHART_HEIGHT, alignment: .bottom)
                    Text(day.day.formatted(.dateTime.weekday(.narrow)))
                        .font(.system(size: 9, weight: .medium)).foregroundStyle(.tertiary)
                }
                .help("\(day.day.formatted(.dateTime.weekday(.wide))): \(compactTokens(day.tokens)) tokens")
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Top models by tokens: share of the week, and estimated cost where the price is known.
struct ModelBreakdown: View {
    let models: [ModelUsage]
    let total: Int
    let tint: Color

    var body: some View {
        VStack(spacing: 5) {
            ForEach(models) { model in
                let share = Double(model.tokens) / Double(max(total, 1))
                HStack(spacing: 6) {
                    Text(modelDisplayName(model.model)).frame(width: MODEL_NAME_WIDTH, alignment: .leading).lineLimit(1)
                    ShareBar(share: share, tint: tint)
                    Text(model.cost.map { usdText($0) } ?? share.formatted(.percent.precision(.fractionLength(0))))
                        .foregroundStyle(.secondary).frame(width: MODEL_COST_WIDTH, alignment: .trailing)
                }
                .font(.system(size: 10.5))
                .monospacedDigit()
                .help("\(compactTokens(model.tokens)) tokens, \(share.formatted(.percent.precision(.fractionLength(0)))) of the week")
            }
        }
    }
}

struct ShareBar: View {
    let share: Double
    let tint: Color

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.08))
                Capsule().fill(tint).frame(width: max(4, geo.size.width * share))
            }
        }
        .frame(height: 5)
    }
}
