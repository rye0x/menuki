import SwiftUI

/// The details card fits the room beside the panel: this wide when it can be, narrower near the screen's edge,
/// down to where its numbers would start to squeeze.
let STATS_DETAILS_WIDTHS: ClosedRange<CGFloat> = 212...236
/// Inside the details card. The card's top sits this far above the account's title, so the two titles line up.
let STATS_DETAILS_PADDING: CGFloat = 14
/// Hover this long before the details open, so moving the pointer across the panel doesn't flash them.
let STATS_HOVER_DELAY: Duration = .milliseconds(150)
/// Grace period to move the pointer from the row into the details.
let STATS_LEAVE_DELAY: Duration = .milliseconds(250)

/// When an account's details are open: after a short hover on its stats row, kept open while the pointer
/// is on the row or the details, closed a moment after it leaves both.
@MainActor
final class StatsHover: ObservableObject {
    @Published var isPresented = false
    private var isOverRow = false
    private var isOverDetails = false
    private var pending: Task<Void, Never>?

    func pointerOnRow(_ isInside: Bool, enabled: Bool) {
        isOverRow = isInside && enabled
        schedule()
    }

    func pointerOnDetails(_ isInside: Bool) {
        isOverDetails = isInside
        schedule()
    }

    private func schedule() {
        pending?.cancel()
        let shouldShow = isOverRow || isOverDetails
        guard shouldShow != isPresented else { return }
        pending = Task {
            try? await Task.sleep(for: shouldShow ? STATS_HOVER_DELAY : STATS_LEAVE_DELAY)
            guard !Task.isCancelled else { return }
            isPresented = shouldShow
        }
    }
}

/// Always-visible line at the bottom of an account's section: the week's tokens and estimated cost.
/// Hovering or clicking it opens the details beside the panel; `AccountSection` places them.
struct StatsSummaryRow: View {
    let account: AccountConfig
    let stats: UsageStats?
    let isLoading: Bool
    @ObservedObject var hover: StatsHover
    @State private var isOverRow = false

    private var hasDetails: Bool { (stats?.replyCount ?? 0) > 0 }
    private var summary: String { statsSummary(stats, isLoading: isLoading) }

    var body: some View {
        Button { if hasDetails { hover.isPresented.toggle() } } label: { row }
            .buttonStyle(.plain)
            .onHover { isOverRow = $0; hover.pointerOnRow($0, enabled: hasDetails) }
            .onReceive(NotificationCenter.default.publisher(for: Demo.SHOW_STATS)) { note in
                guard Demo.isEnabled, account.id == Demo.accounts.first?.id, hasDetails else { return }
                hover.isPresented = note.object as? Bool ?? true
            }
            .accessibilityLabel("Last \(STATS_DAYS) days: \(summary)")
            .accessibilityHint(hasDetails ? "Shows tokens, cost and models" : "")
    }

    private var row: some View {
        HStack(spacing: 6) {
            Text("\(STATS_DAYS) days").foregroundStyle(.secondary)
            Spacer(minLength: 4)
            Text(summary).fontWeight(.medium).lineLimit(1).minimumScaleFactor(0.85)
            Image(systemName: "chevron.right")
                .font(.system(size: 9, weight: .semibold)).foregroundStyle(.secondary)
                .opacity(hasDetails ? 1 : 0)
        }
        .font(.system(size: 11.5))
        .monospacedDigit()
        .padding(.horizontal, PANEL_ROW_INSET).frame(height: PANEL_ROW_HEIGHT)
        .menuRowHighlight(hover.isPresented || (isOverRow && hasDetails))
        .contentShape(Rectangle())
    }
}

/// The week in detail, in a card of the panel's glass: the account, its total, then the chart and models.
struct StatsDetailsCard: View {
    let account: AccountConfig
    let stats: UsageStats
    let width: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(account.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Spacer()
                Text(statsSummary(stats, isLoading: false)).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
            }
            StatsDetail(stats: stats, tint: account.tint)
        }
        .padding(STATS_DETAILS_PADDING)
        .frame(width: width)
        .foregroundStyle(PANEL_TEXT.primary, PANEL_TEXT.secondary, PANEL_TEXT.tertiary)
        .background(PanelGlass())
        .environment(\.colorScheme, .dark)
    }
}

/// "1.2B tokens · ≈ $261", or what to show while there's nothing to add up yet.
func statsSummary(_ stats: UsageStats?, isLoading: Bool) -> String {
    guard let stats else { return isLoading ? "Reading history…" : "–" }
    guard stats.replyCount > 0 else { return "No activity" }
    let tokens = "\(compactTokens(stats.totalTokens)) tokens"
    return stats.hasCost ? "\(tokens) · ≈ \(usdText(stats.estimatedCost))" : tokens
}
