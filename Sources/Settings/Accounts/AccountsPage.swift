import SwiftUI

struct AccountsPage: View {
    @ObservedObject var accounts: AccountsStore
    @State private var expandedID: AccountConfig.ID?
    @State private var folders: [LoginFolder] = []

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SettingsPageHeader(title: "Accounts", subtitle: "Each account reads one Claude Code or Codex login on this Mac.") {
                Button { expandedID = accounts.addAccount() } label: { Label("Add Account", systemImage: "plus") }
                    .controlSize(.small)
            }
            if accounts.accounts.isEmpty {
                SettingsCard { Text("No accounts yet. Add one to start tracking usage.").foregroundStyle(.secondary) }
            }
            ForEach(accounts.accounts) { account in
                if let binding = binding(for: account.id) {
                    AccountEditor(account: binding, folders: $folders, isExpanded: expandedID == account.id,
                                  onToggle: { toggle(account.id) }, store: accounts)
                }
            }
            setupHint
        }
        .onAppear {
            folders = detectAllLogins()
            expandedID = expandedID ?? accounts.accounts.first?.id
        }
    }

    private var setupHint: some View {
        HStack(spacing: 4) {
            Text("Each extra account needs its own config folder.")
            Link("How to add one", destination: SETUP_GUIDE_URL)
        }
        .font(.system(size: 11)).foregroundStyle(.secondary)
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
