import SwiftUI

let STATS_POPOVER_WIDTH: CGFloat = 248
/// Hover this long before the details open, so moving the pointer across the panel doesn't flash them.
let STATS_HOVER_DELAY: Duration = .milliseconds(300)
/// Grace period to move the pointer from the row into the details.
let STATS_LEAVE_DELAY: Duration = .milliseconds(250)

/// Always-visible line at the bottom of an account's section: the week's tokens and estimated cost.
/// Hovering it opens the details to the right of the panel; clicking does the same.
struct StatsSummaryRow: View {
    let account: AccountConfig
    let stats: UsageStats?
    let isLoading: Bool
    @State private var isPresented = false
    @State private var isOverRow = false
    @State private var isOverDetails = false
    @State private var hoverTask: Task<Void, Never>?

    private var hasDetails: Bool { (stats?.replyCount ?? 0) > 0 }

    var body: some View {
        Button { if hasDetails { isPresented.toggle() } } label: { row }
            .buttonStyle(.plain)
            .onHover { isOverRow = $0; scheduleUpdate() }
            .popover(isPresented: $isPresented, arrowEdge: .trailing) { details }
            .onReceive(NotificationCenter.default.publisher(for: Demo.SHOW_STATS)) { note in
                guard Demo.isEnabled, account.id == Demo.accounts.first?.id, hasDetails else { return }
                isPresented = note.object as? Bool ?? true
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
        .menuRowHighlight(isPresented || (isOverRow && hasDetails))
        .contentShape(Rectangle())
    }

    @ViewBuilder private var details: some View {
        if let stats {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(account.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    Spacer()
                    Text(summary).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                }
                StatsDetail(stats: stats, tint: account.tint)
            }
            .padding(14)
            .frame(width: STATS_POPOVER_WIDTH)
            .background(PopoverGlass())
            .environment(\.colorScheme, .dark)
            .onHover { isOverDetails = $0; scheduleUpdate() }
        }
    }

    private var summary: String {
        guard let stats else { return isLoading ? "Reading history…" : "–" }
        guard stats.replyCount > 0 else { return "No activity" }
        let tokens = "\(compactTokens(stats.totalTokens)) tokens"
        return stats.hasCost ? "\(tokens) · ≈ \(usdText(stats.estimatedCost))" : tokens
    }

    private func scheduleUpdate() {
        hoverTask?.cancel()
        let shouldShow = hasDetails && (isOverRow || isOverDetails)
        guard shouldShow != isPresented else { return }
        hoverTask = Task {
            try? await Task.sleep(for: shouldShow ? STATS_HOVER_DELAY : STATS_LEAVE_DELAY)
            guard !Task.isCancelled else { return }
            isPresented = shouldShow
        }
    }
}
