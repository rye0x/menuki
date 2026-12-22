import SwiftUI

@MainActor
final class AccountsStore: ObservableObject {
    private static let DEFAULTS_KEY = "accounts"

    @Published var accounts: [AccountConfig] {
        didSet { save() }
    }
    private let persists: Bool
    /// Saved entries this version can't read; written back untouched so they aren't lost.
    private var unreadable: [Any] = []

    init() {
        persists = !Demo.isEnabled
        if Demo.isEnabled {
            accounts = Demo.accounts
        } else if let saved = Self.loadSaved() {
            accounts = saved.accounts
            unreadable = saved.unreadable
        } else {
            accounts = Self.defaultAccounts()
        }
    }

    var shownAccounts: [AccountConfig] { accounts.filter(\.isShown) }

    /// Set to open the guided "Add Account" setup next time the Accounts page shows, for example from the panel.
    @Published var showsLoginSetup = false
    /// Set to open this account's card next time the Accounts page shows, for example to fix its login.
    @Published var accountToReveal: AccountConfig.ID?

    /// Adds an account with the first color no other account uses.
    @discardableResult
    func addAccount(name: String = "New account", provider: Provider = .claudeCode, configDir: String = "") -> AccountConfig.ID {
        let used = Set(accounts.map(\.accent))
        let accent = AccentColor.allCases.first { !used.contains($0) } ?? .butter
        let label = name.first.map { String($0).uppercased() } ?? "N"
        let account = AccountConfig(name: name, menuLabel: label, provider: provider, configDir: configDir, accent: accent)
        accounts.append(account)
        return account.id
    }

    /// Whether an account already reads this login.
    func hasAccount(for setup: LoginSetup) -> Bool {
        accounts.contains { $0.provider == setup.provider && $0.configDir == setup.configDir }
    }

    func removeAccount(_ id: AccountConfig.ID) {
        accounts.removeAll { $0.id == id }
    }

    /// Drag and drop: puts the dragged account where the target account is.
    func moveAccount(_ id: AccountConfig.ID, to targetID: AccountConfig.ID) {
        accounts = reordered(accounts, moving: id, to: targetID)
    }

    private func save() {
        guard persists, let text = SavedAccounts(accounts: accounts, unreadable: unreadable).encoded() else { return }
        UserDefaults.standard.set(text, forKey: Self.DEFAULTS_KEY)
    }

    private static func loadSaved() -> SavedAccounts? {
        UserDefaults.standard.string(forKey: DEFAULTS_KEY).flatMap(SavedAccounts.decode)
    }

    /// First run: one account per Claude Code folder, and per signed-in Codex or Grok Build folder, found on this Mac.
    private static func defaultAccounts() -> [AccountConfig] {
        let folders = LoginFolder.detectAll(for: .claudeCode) + LoginFolder.signedIn(for: .codex) + LoginFolder.signedIn(for: .cursor)
        let palette = AccentColor.allCases
        return folders.enumerated().map { index, folder in
            let name = defaultAccountName(for: folder)
            return AccountConfig(name: name, menuLabel: String(name.prefix(1)), provider: folder.provider,
                                 configDir: folder.configDir, accent: palette[index % palette.count])
        }
    }

}

/// "~/.claude-work" → "Work"; a default folder takes the service's name.
func defaultAccountName(for folder: LoginFolder) -> String {
    guard !folder.configDir.isEmpty else { return folder.provider.tag }
    return String(folder.configDir.dropFirst("~/".count + folder.provider.extraFolderPrefix.count)).capitalized
}

/// The list with `id` moved into `targetID`'s place: dropping on a later card puts it after that card,
/// on an earlier card before it. Unknown IDs, or dropping a card on itself, change nothing.
func reordered(_ accounts: [AccountConfig], moving id: AccountConfig.ID, to targetID: AccountConfig.ID) -> [AccountConfig] {
    guard id != targetID,
          let from = accounts.firstIndex(where: { $0.id == id }),
          let to = accounts.firstIndex(where: { $0.id == targetID }) else { return accounts }
    var result = accounts
    result.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
    return result
}
