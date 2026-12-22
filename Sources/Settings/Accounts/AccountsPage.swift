import SwiftUI

struct AccountsPage: View {
    @ObservedObject var accounts: AccountsStore
    @ObservedObject var usage: UsageStore
    let stats: StatsStore
    @State private var expandedID: AccountConfig.ID?
    @State private var dropTargetID: AccountConfig.ID?
    @State private var folders: [LoginFolder] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "Accounts", subtitle: "Each account reads one login on this Mac.") {
                HStack(spacing: 8) {
                    refreshButton
                    Menu {
                        Button("Add Manually") { expandedID = accounts.addAccount() }
                    } label: {
                        Label("Add Account", systemImage: "plus")
                    } primaryAction: {
                        accounts.showsLoginSetup = true
                    }
                    .fixedSize()
                    .help("A step-by-step guide to sign in and add an account")
                }
                .controlSize(.small)
            }
            if accounts.accounts.isEmpty {
                SettingsCard {
                    Text("No accounts yet. Menuki shows you how to sign in to Claude Code, Codex, Cursor or Gemini, step by step.")
                        .foregroundStyle(.secondary)
                    Button("Set Up an Account") { accounts.showsLoginSetup = true }
                }
            }
            ForEach(accounts.accounts) { account in
                if let binding = binding(for: account.id) {
                    AccountEditor(account: binding, folders: $folders, isExpanded: expandedID == account.id,
                                  onToggle: { toggle(account.id) }, store: accounts)
                        .overlay(dropHighlight(for: account.id))
                        .draggable(account.id.uuidString) { DragPreview(account: account) }
                        .dropDestination(for: String.self) { items, _ in drop(items, on: account.id) } isTargeted: { isOver in
                            dropTargetID = isOver ? account.id : (dropTargetID == account.id ? nil : dropTargetID)
                        }
                }
            }
            setupHint
        }
        .onAppear {
            folders = detectAllLogins()
            revealRequestedAccount()
        }
        .onChange(of: accounts.accountToReveal) { revealRequestedAccount() }
        .sheet(isPresented: $accounts.showsLoginSetup) {
            LoginSetupSheet(store: accounts) { added in
                accounts.showsLoginSetup = false
                guard let added else { return }
                expandedID = added
                rereadLogins()
            }
        }
    }

    /// Opens the card the panel asked for, once.
    private func revealRequestedAccount() {
        guard let id = accounts.accountToReveal else { return }
        expandedID = id
        accounts.accountToReveal = nil
    }

    /// After signing in or out: rereads every login folder and refetches usage, without quitting Menuki.
    private func rereadLogins() {
        folders = detectAllLogins()
        Task {
            async let limits: Void = usage.refresh(force: true)
            async let history: Void = stats.load(accounts.shownAccounts, force: true)
            _ = await (limits, history)
        }
    }

    private var refreshButton: some View {
        Button(action: rereadLogins) {
            Label("Refresh", systemImage: "arrow.clockwise")
        }
        .disabled(usage.isRefreshing)
        .help("Reread logins and usage after signing in to another account")
    }

    private var setupHint: some View {
        HStack(spacing: 4) {
            Text("Add Account shows you how to sign in another account, step by step.")
            Link("Setup guide", destination: SETUP_GUIDE_URL)
        }
        .font(.system(size: 11)).foregroundStyle(.secondary)
    }

    private func drop(_ items: [String], on targetID: AccountConfig.ID) -> Bool {
        guard let id = items.first.flatMap(UUID.init(uuidString:)), id != targetID else { return false }
        withAnimation(.snappy(duration: 0.2)) { accounts.moveAccount(id, to: targetID) }
        return true
    }

    /// An outline in the theme's accent on the card a drag is over.
    private func dropHighlight(for id: AccountConfig.ID) -> some View {
        RoundedRectangle(cornerRadius: CARD_RADIUS, style: .continuous)
            .strokeBorder(themeAccent, lineWidth: 2)
            .opacity(dropTargetID == id ? 1 : 0)
            .allowsHitTesting(false)
    }

    private func toggle(_ id: AccountConfig.ID) {
        withAnimation(.snappy(duration: 0.2)) { expandedID = expandedID == id ? nil : id }
    }

    private func binding(for id: AccountConfig.ID) -> Binding<AccountConfig>? {
        guard let current = accounts.accounts.first(where: { $0.id == id }) else { return nil }
        return Binding(
            get: { accounts.accounts.first { $0.id == id } ?? current },
            set: { updated in
                guard let index = accounts.accounts.firstIndex(where: { $0.id == id }) else { return }
                accounts.accounts[index] = updated
            })
    }
}

/// Every login folder on this Mac, for all services.
func detectAllLogins() -> [LoginFolder] {
    Provider.allCases.flatMap(LoginFolder.detectAll)
}

/// What follows the pointer while an account is dragged.
struct DragPreview: View {
    let account: AccountConfig

    var body: some View {
        HStack(spacing: 8) {
            AccountBadge(account: account, size: 22)
            Text(account.name).font(.system(size: 12, weight: .semibold))
        }
        .padding(8)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}
