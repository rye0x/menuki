import SwiftUI

@MainActor
final class AccountsStore: ObservableObject {
    private static let DEFAULTS_KEY = "accounts"

    @Published var accounts: [AccountConfig] {
        didSet { save() }
    }
    private let persists: Bool

    init() {
        persists = !Demo.isEnabled
        accounts = Demo.isEnabled ? Demo.accounts : Self.loadSaved() ?? Self.defaultAccounts()
    }

    func addAccount() -> AccountConfig.ID {
        let used = Set(accounts.map(\.accent))
        let accent = AccentColor.allCases.first { !used.contains($0) } ?? .butter
        let account = AccountConfig(name: "New account", menuLabel: "N", accent: accent)
        accounts.append(account)
        return account.id
    }

    func removeAccount(_ id: AccountConfig.ID) {
        accounts.removeAll { $0.id == id }
    }

    func moveAccount(_ id: AccountConfig.ID, by offset: Int) {
        guard let index = accounts.firstIndex(where: { $0.id == id }),
              accounts.indices.contains(index + offset) else { return }
        accounts.swapAt(index, index + offset)
    }

    private func save() {
        guard persists else { return }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes]
        guard let data = try? encoder.encode(accounts) else { return }
        UserDefaults.standard.set(String(decoding: data, as: UTF8.self), forKey: Self.DEFAULTS_KEY)
    }

    private static func loadSaved() -> [AccountConfig]? {
        guard let text = UserDefaults.standard.string(forKey: DEFAULTS_KEY) else { return nil }
        return try? JSONDecoder().decode([AccountConfig].self, from: Data(text.utf8))
    }

    /// First run: one account per Claude Code folder, and per signed-in Codex folder, found on this Mac.
    private static func defaultAccounts() -> [AccountConfig] {
        let folders = LoginFolder.detectAll(for: .claudeCode) + LoginFolder.signedIn(for: .codex)
        let palette = AccentColor.allCases
        return folders.enumerated().map { index, folder in
            let name = defaultName(for: folder)
            return AccountConfig(name: name, menuLabel: String(name.prefix(1)), provider: folder.provider,
                                 configDir: folder.configDir, accent: palette[index % palette.count])
        }
    }

    /// "~/.claude-work" → "Work"; a default folder takes the service's name.
    private static func defaultName(for folder: LoginFolder) -> String {
        guard !folder.configDir.isEmpty else { return folder.provider.tag }
        return String(folder.configDir.dropFirst("~/".count + folder.provider.extraFolderPrefix.count)).capitalized
    }
}
