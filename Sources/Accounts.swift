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

    /// Short tag shown on each account card, so the service is clear without opening Settings.
    var tag: String {
        switch self {
        case .claudeCode: return "Claude"
        }
    }
}

extension Color {
    /// A color with separate light and dark mode values, given as 0xRRGGBB.
    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let value = isDark ? dark : light
            return NSColor(srgbRed: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255,
                           blue: CGFloat(value & 0xFF) / 255, alpha: 1)
        })
    }
}

/// Soft palette built around the bunny's butter yellow.
enum AccentColor: String, Codable, CaseIterable, Identifiable {
    case butter, sage, lavender, sky, rose, mint, sand, charcoal

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .butter: return Color(light: 0xE9B730, dark: 0xF7C948)
        case .sage: return Color(light: 0x7FA872, dark: 0x9FC892)
        case .lavender: return Color(light: 0x8E87E6, dark: 0xADA8FF)
        case .sky: return Color(light: 0x5EA9BE, dark: 0x85D1DB)
        case .rose: return Color(light: 0xE58AA2, dark: 0xF6A9BC)
        case .mint: return Color(light: 0x5BB896, dark: 0x86D9BA)
        case .sand: return Color(light: 0xBF9C6B, dark: 0xD9BC8E)
        case .charcoal: return Color(light: 0x3A3A3C, dark: 0xD8D8DC)
        }
    }

    /// System colors saved by version 1 map to their closest palette color.
    private static let LEGACY_NAMES: [String: AccentColor] = [
        "teal": .mint, "indigo": .lavender, "blue": .sky, "purple": .lavender,
        "pink": .rose, "orange": .sand, "green": .sage,
    ]

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = AccentColor(rawValue: raw) ?? Self.LEGACY_NAMES[raw] ?? .butter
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

/// A Claude Code config folder on this Mac, with the email signed in there.
struct ClaudeFolder: Identifiable, Hashable {
    /// Empty means the default ~/.claude.
    let configDir: String
    let email: String?

    var id: String { configDir }
    var displayPath: String { configDir.isEmpty ? "~/.claude" : configDir }

    /// The default ~/.claude plus every ~/.claude-* folder Claude Code has used.
    static func detectAll() -> [ClaudeFolder] {
        guard !Demo.isEnabled else { return Demo.folders }
        let home = NSHomeDirectory()
        let entries = (try? FileManager.default.contentsOfDirectory(atPath: home)) ?? []
        let extra = entries
            .filter { $0.hasPrefix(".claude-") && FileManager.default.fileExists(atPath: "\(home)/\($0)/.claude.json") }
            .sorted()
            .map { "~/\($0)" }
        return ([""] + extra).map { ClaudeFolder(configDir: $0, email: signedInEmail(configDir: $0)) }
    }

    /// Claude Code keeps the signed-in account in .claude.json: ~/.claude.json for the default folder.
    static func signedInEmail(configDir: String) -> String? {
        let home = NSHomeDirectory()
        let path = configDir.isEmpty ? "\(home)/.claude.json" : "\((configDir as NSString).expandingTildeInPath)/.claude.json"
        guard let data = FileManager.default.contents(atPath: path),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let account = json["oauthAccount"] as? [String: Any] else { return nil }
        return account["emailAddress"] as? String
    }
}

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

    /// First run: one account per Claude Code folder found on this Mac.
    private static func defaultAccounts() -> [AccountConfig] {
        let palette = AccentColor.allCases
        return ClaudeFolder.detectAll().enumerated().map { index, folder in
            let name = folder.configDir.isEmpty
                ? "Claude"
                : String(folder.configDir.dropFirst("~/.claude-".count)).capitalized
            return AccountConfig(name: name, menuLabel: String(name.prefix(1)), configDir: folder.configDir,
                                 accent: palette[index % palette.count])
        }
    }
}
