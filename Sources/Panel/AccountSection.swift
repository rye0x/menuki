import SwiftUI

/// One account in the panel, laid out like a macOS menu section: a gray title line, the limits,
/// then the week's stats row. No box around it; dividers between sections do the grouping.
/// The week's details open beside the whole section, their title level with the account's.
struct AccountSection: View {
    let account: AccountConfig
    let state: AccountState?
    @ObservedObject var stats: StatsStore
    /// Opens Settings → Accounts at this account, to fix its login.
    let onOpenSettings: () -> Void
    @StateObject private var hover = StatsHover()

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            title
            limits.padding(.horizontal, PANEL_ROW_INSET)
            if account.provider.hasLocalHistory {
                StatsSummaryRow(account: account, stats: stats.stats[account.id],
                                isLoading: stats.loading.contains(account.id), hover: hover)
            }
        }
        .background(details)
    }

    @ViewBuilder private var details: some View {
        if let weekStats = stats.stats[account.id], weekStats.replyCount > 0 {
            SidePanel(isPresented: $hover.isPresented, widths: STATS_DETAILS_WIDTHS, raisedBy: STATS_DETAILS_PADDING,
                      onHover: hover.pointerOnDetails) { width in
                StatsDetailsCard(account: account, stats: weekStats, width: width)
            }
        }
    }

    /// "Personal" on the left, after a dot in the account's color: the bars lose that color near a limit,
    /// and the dot keeps them tied to their account. The service and plan sit on the right, quieter.
    private var title: some View {
        HStack(spacing: 6) {
            Circle().fill(account.tint).frame(width: 6, height: 6)
            Text(account.name).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 6)
            Text([account.provider.tag, state?.plan?.capitalized].compactMap { $0 }.joined(separator: " "))
                .font(.system(size: 11)).foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .padding(.horizontal, PANEL_ROW_INSET)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var limits: some View {
        if let state, !state.windows.isEmpty {
            VStack(spacing: 7) {
                ForEach(state.windows) { MeterRow(window: $0, tint: account.tint) }
            }
        } else if state?.problem == nil {
            ProgressView().controlSize(.small).frame(maxWidth: .infinity)
        }
        if let problem = state?.problem {
            VStack(alignment: .leading, spacing: 4) {
                Label(problem, systemImage: "exclamationmark.circle")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if state?.isLoginProblem == true {
                    Button("Open Settings", action: onOpenSettings)
                        .buttonStyle(.link)
                        .padding(.leading, 20)
                }
            }
            .font(.system(size: 11))
        }
    }
}
