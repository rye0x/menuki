import SwiftUI

/// The account's own color until a limit is close, then orange and red.
func meterColor(_ percent: Double, tint: Color) -> Color {
    if percent >= 90 { return .red }
    if percent >= 75 { return .orange }
    return tint
}

func shortResetText(_ date: Date?) -> String? {
    guard let date else { return nil }
    let seconds = Int(date.timeIntervalSinceNow)
    guard seconds > 0 else { return "now" }
    if seconds >= 86_400 { return date.formatted(.dateTime.weekday(.abbreviated).hour()) }
    let hours = seconds / 3600, minutes = (seconds % 3600) / 60
    return hours > 0 ? "\(hours)h \(minutes)m" : "\(minutes)m"
}

/// Native translucent material, the same one macOS uses for popovers.
struct VibrancyBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

struct AccountBadge: View {
    let account: AccountConfig
    var size: CGFloat = 18

    var body: some View {
        Text(account.menuLabel.prefix(2))
            .font(.system(size: size * 0.5, weight: .bold, design: .rounded))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(account.tint.gradient, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
    }
}

struct MeterRow: View {
    let window: UsageWindow
    let tint: Color

    private var color: Color { meterColor(window.percent, tint: tint) }

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(window.title)
                Spacer(minLength: 4)
                if let reset = shortResetText(window.resetsAt) {
                    Text(reset).font(.system(size: 10)).foregroundStyle(.secondary)
                }
                Text("\(Int(window.percent.rounded()))%")
                    .fontWeight(.semibold)
                    .foregroundStyle(color)
                    .frame(minWidth: 30, alignment: .trailing)
            }
            .font(.system(size: 11.5))
            .monospacedDigit()
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(tint.opacity(0.15))
                    Capsule()
                        .fill(LinearGradient(colors: [color.opacity(0.6), color], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(4, geo.size.width * min(max(window.percent, 0), 100) / 100))
                }
            }
            .frame(height: 4)
        }
        .help(window.resetsAt.map { "Resets \($0.formatted(date: .abbreviated, time: .shortened))" } ?? "")
        .accessibilityElement(children: .combine)
    }
}

struct AccountCard: View {
    let account: AccountConfig
    let state: AccountState?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                AccountBadge(account: account)
                Text(account.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Spacer()
                if let plan = state?.plan {
                    Text(plan.capitalized).font(.system(size: 10, weight: .medium)).foregroundStyle(account.tint)
                }
            }
            content
        }
        .padding(10)
        .background(
            LinearGradient(colors: [account.tint.opacity(0.16), account.tint.opacity(0.06)],
                           startPoint: .topLeading, endPoint: .bottomTrailing),
            in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(account.tint.opacity(0.18)))
    }

    @ViewBuilder private var content: some View {
        if let state, !state.windows.isEmpty {
            ForEach(state.windows) { MeterRow(window: $0, tint: account.tint) }
        } else if state?.problem == nil {
            ProgressView().controlSize(.small).frame(maxWidth: .infinity)
        }
        if let problem = state?.problem {
            Label(problem, systemImage: "exclamationmark.circle")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct UsagePanel: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var accounts: AccountsStore
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(spacing: 8) {
            header
            if accounts.accounts.isEmpty {
                Text("No accounts yet. Add one in Settings.")
                    .font(.system(size: 11)).foregroundStyle(.secondary).padding(.vertical, 8)
            }
            ForEach(accounts.accounts) { account in
                AccountCard(account: account, state: store.states[account.id])
            }
        }
        .padding(10)
        .frame(width: 264)
        .background(VibrancyBackground().ignoresSafeArea())
        .task { await store.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            Task { await store.refresh() }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Text("Tokki").font(.system(size: 12.5, weight: .bold, design: .rounded))
            if let updated = store.lastUpdated {
                Text(updated.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 10)).foregroundStyle(.tertiary).monospacedDigit()
            }
            Spacer()
            if store.isRefreshing {
                ProgressView().controlSize(.mini).frame(width: 12)
            } else {
                iconButton("arrow.clockwise", label: "Refresh") { Task { await store.refresh() } }
            }
            iconButton("gearshape", label: "Settings") {
                openSettings()
                NSApp.activate(ignoringOtherApps: true)
            }
            iconButton("power", label: "Quit Tokki") { NSApp.terminate(nil) }
        }
        .padding(.horizontal, 2)
        .frame(height: 18)
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 11, weight: .medium)).frame(width: 12)
        }
        .buttonStyle(.borderless)
        .foregroundStyle(.secondary)
        .help(label)
        .accessibilityLabel(label)
    }
}
