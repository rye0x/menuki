import CryptoKit
import SwiftUI

/// A usage source. Add a case here and a branch in `fetchUsage` to support another tool.
enum Provider: String, Codable, CaseIterable, Identifiable {
    case claudeCode

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .claudeCode: return "Claude Code"
        }
    }
}

enum AccentColor: String, Codable, CaseIterable, Identifiable {
    case teal, indigo, blue, purple, pink, orange, green, mint

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .teal: return .teal
        case .indigo: return .indigo
        case .blue: return .blue
        case .purple: return .purple
        case .pink: return .pink
        case .orange: return .orange
        case .green: return .green
        case .mint: return .mint
        }
    }
}

struct AccountConfig: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var menuLabel: String
    var provider = Provider.claudeCode
    /// Claude Code config folder, as set with CLAUDE_CONFIG_DIR. Empty means the default ~/.claude.
    var configDir = ""
    var accent: AccentColor
    var showsInMenuBar = true

    var tint: Color { accent.color }

    var folderDisplayName: String { configDir.isEmpty ? "~/.claude" : configDir }

    /// Claude Code stores each config folder's login under its own Keychain item,
    /// suffixed with a hash of the folder's absolute path.
    var keychainService: String {
        guard !configDir.isEmpty else { return "Claude Code-credentials" }
        var path = (configDir as NSString).expandingTildeInPath
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        let hex = SHA256.hash(data: Data(path.utf8)).map { String(format: "%02x", $0) }.joined()
        return "Claude Code-credentials-\(hex.prefix(8))"
    }
}

@MainActor
final class AccountsStore: ObservableObject {
    private static let DEFAULTS_KEY = "accounts"

    @Published var accounts: [AccountConfig] {
        didSet { save() }
    }

    init() {
        accounts = Self.loadSaved() ?? Self.detectClaudeFolders()
    }

    func addAccount() -> AccountConfig.ID {
        let used = Set(accounts.map(\.accent))
        let accent = AccentColor.allCases.first { !used.contains($0) } ?? .teal
        let account = AccountConfig(name: "New account", menuLabel: "N", accent: accent)
        accounts.append(account)
        return account.id
    }

    func removeAccount(_ id: AccountConfig.ID) {
        accounts.removeAll { $0.id == id }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(accounts) else { return }
        UserDefaults.standard.set(String(decoding: data, as: UTF8.self), forKey: Self.DEFAULTS_KEY)
    }

    private static func loadSaved() -> [AccountConfig]? {
        guard let text = UserDefaults.standard.string(forKey: DEFAULTS_KEY) else { return nil }
        return try? JSONDecoder().decode([AccountConfig].self, from: Data(text.utf8))
    }

    /// First run: the default ~/.claude plus every ~/.claude-* folder Claude Code has used.
    private static func detectClaudeFolders() -> [AccountConfig] {
        let home = NSHomeDirectory()
        let entries = (try? FileManager.default.contentsOfDirectory(atPath: home)) ?? []
        let folders = entries
            .filter { $0.hasPrefix(".claude-") && FileManager.default.fileExists(atPath: "\(home)/\($0)/.claude.json") }
            .sorted()
        let palette = AccentColor.allCases
        let extra = folders.enumerated().map { index, folder in
            let name = String(folder.dropFirst(".claude-".count)).capitalized
            return AccountConfig(name: name, menuLabel: String(name.prefix(1)), configDir: "~/\(folder)",
                                 accent: palette[(index + 1) % palette.count])
        }
        return [AccountConfig(name: "Claude", menuLabel: "C", accent: .teal)] + extra
    }
}
