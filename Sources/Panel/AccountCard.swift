import SwiftUI

struct AccountCard: View {
    let account: AccountConfig
    let state: AccountState?
    @ObservedObject var stats: StatsStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            limits
            StatsSummaryRow(account: account, stats: stats.stats[account.id],
                            isLoading: stats.loading.contains(account.id))
        }
        .padding(10)
        .background(GLASS_CARD_FILL, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(GLASS_CARD_STROKE))
    }

    private var header: some View {
        HStack(spacing: 6) {
            AccountBadge(account: account, size: 16)
            Text(account.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            HStack(spacing: 3) {
                BrandLogoView(logo: account.provider.logo, size: 10)
                Text(account.provider.tag)
            }
            .font(.system(size: 9.5, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 5).padding(.vertical, 1.5)
            .background(GLASS_INSET_FILL, in: Capsule())
            Spacer()
            if let plan = state?.plan {
                Text(plan.capitalized).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder private var limits: some View {
        if let state, !state.windows.isEmpty {
            ForEach(state.windows) { MeterRow(window: $0, tint: account.tint) }
        } else if state?.problem == nil {
            ProgressView().controlSize(.small).frame(maxWidth: .infinity)
        }
        if let problem = state?.problem {
            VStack(alignment: .leading, spacing: 4) {
                Label(problem, systemImage: "exclamationmark.circle")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Link("Setup guide", destination: SETUP_GUIDE_URL)
                    .padding(.leading, 20)
            }
            .font(.system(size: 10.5))
        }
    }
}
