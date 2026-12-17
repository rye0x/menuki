import SwiftUI

struct AccountEditor: View {
    @Binding var account: AccountConfig
    @Binding var folders: [LoginFolder]
    let isExpanded: Bool
    let onToggle: () -> Void
    let store: AccountsStore

    var body: some View {
        SettingsCard {
            header
            if isExpanded {
                Divider()
                AccountFields(account: $account, folders: $folders)
                Divider()
                actions
            }
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            AccountBadge(account: account, size: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(account.name).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                HStack(spacing: 4) {
                    BrandLogoView(logo: account.provider.logo, size: 10)
                    Text(loginSummary).lineLimit(1)
                }
                .font(.system(size: 11)).foregroundStyle(.secondary)
            }
            Spacer()
            Toggle("Menu bar", isOn: $account.showsInMenuBar)
                .toggleStyle(.switch).controlSize(.mini).font(.system(size: 11))
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold)).foregroundStyle(.tertiary)
                .rotationEffect(.degrees(isExpanded ? 90 : 0))
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onToggle)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(isExpanded ? "Collapse" : "Edit")
    }

    private var loginSummary: String {
        let email = folders.first { $0.provider == account.provider && $0.configDir == account.configDir }?.email
            ?? "not signed in"
        return "\(account.folderDisplayName) · \(email)"
    }

    private var actions: some View {
        HStack {
            Button("Move Up") { store.moveAccount(account.id, by: -1) }
                .disabled(store.accounts.first?.id == account.id)
            Button("Move Down") { store.moveAccount(account.id, by: 1) }
                .disabled(store.accounts.last?.id == account.id)
            Spacer()
            Button("Remove Account", role: .destructive) { store.removeAccount(account.id) }
        }
        .controlSize(.small)
    }
}
