import SwiftUI

let INK = Color(light: 0x262626, dark: 0x262626)
let WARN = Color(light: 0xE08A1E, dark: 0xF2A541)
let DANGER = Color(light: 0xD9473F, dark: 0xF26B63)

/// The account's own color until a limit is close, then amber and red.
func meterColor(_ percent: Double, tint: Color) -> Color {
    if percent >= 90 { return DANGER }
    if percent >= 75 { return WARN }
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
            .font(.system(size: size * 0.52, weight: .heavy, design: .rounded))
            .foregroundStyle(INK)
            .frame(width: size, height: size)
            .background(account.tint, in: RoundedRectangle(cornerRadius: size * 0.3, style: .continuous))
    }
}

struct MeterRow: View {
    let window: UsageWindow
    let tint: Color

    private var color: Color { meterColor(window.percent, tint: tint) }

    var body: some View {
        VStack(spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(window.title).foregroundStyle(.secondary)
                Spacer(minLength: 4)
                if let reset = shortResetText(window.resetsAt) {
                    Text(reset).font(.system(size: 10)).foregroundStyle(.tertiary)
                }
                Text("\(Int(window.percent.rounded()))%")
                    .fontWeight(.semibold)
                    .foregroundStyle(window.percent >= 75 ? color : .primary)
                    .frame(minWidth: 30, alignment: .trailing)
            }
            .font(.system(size: 11.5))
            .monospacedDigit()
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.primary.opacity(0.08))
                    Capsule().fill(color)
                        .frame(width: max(6, geo.size.width * min(max(window.percent, 0), 100) / 100))
                }
            }
            .frame(height: 6)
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
                AccountBadge(account: account, size: 16)
                Text(account.name).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Text(account.provider.tag)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 5).padding(.vertical, 1.5)
                    .background(.primary.opacity(0.07), in: Capsule())
                Spacer()
                if let plan = state?.plan {
                    Text(plan.capitalized).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary)
                }
            }
            content
        }
        .padding(10)
        .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder private var content: some View {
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

struct UsagePanel: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var accounts: AccountsStore
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        VStack(spacing: 8) {
            header
            if accounts.accounts.isEmpty {
                VStack(spacing: 4) {
                    Text("No accounts yet.").foregroundStyle(.secondary)
                    Link("Set up Tokki", destination: SETUP_GUIDE_URL)
                }
                .font(.system(size: 11)).padding(.vertical, 8)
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
            HStack(spacing: 5) {
                Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 16, height: 16)
                Text("Tokki").font(.system(size: 12.5, weight: .bold, design: .rounded))
                if Demo.isEnabled {
                    Text("Demo")
                        .font(.system(size: 9, weight: .bold))
                        .padding(.horizontal, 5).padding(.vertical, 1)
                        .background(AccentColor.butter.color, in: Capsule())
                        .foregroundStyle(INK)
                        .help("Sample data, not your real usage")
                }
            }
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
            iconButton("gearshape", label: "Settings") { open(.accounts) }
            iconButton("power", label: "Quit Tokki") { NSApp.terminate(nil) }
        }
        .padding(.horizontal, 2)
        .frame(height: 18)
    }

    private func open(_ tab: SettingsTab) {
        UserDefaults.standard.set(tab.rawValue, forKey: SETTINGS_TAB_KEY)
        openSettings()
        NSApp.activate(ignoringOtherApps: true)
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
