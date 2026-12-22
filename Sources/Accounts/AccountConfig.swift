import CryptoKit
import SwiftUI

struct AccountConfig: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var menuLabel: String
    var provider = Provider.claudeCode
    /// The tool's config folder (CLAUDE_CONFIG_DIR, CODEX_HOME or GROK_HOME). Empty means the provider's default.
    var configDir = ""
    var accent: AccentColor
    /// Hidden accounts are left out of the menu bar and the panel, and aren't refreshed.
    var isShown = true
    /// Nil plays the default notification sound from the Notifications page.
    var notificationSound: String?
    /// Nil follows the default "When usage refills" choice from the Notifications page.
    var refillAlert: RefillAlert?

    /// `isShown` keeps the key it was first saved under, so existing settings carry over.
    enum CodingKeys: String, CodingKey {
        case id, name, menuLabel, provider, configDir, accent, notificationSound, refillAlert
        case isShown = "showsInMenuBar"
    }

    var tint: Color { accent.color }

    var folderDisplayName: String { configDir.isEmpty ? provider.defaultFolder : configDir }

    var folderURL: URL { URL(fileURLWithPath: (folderDisplayName as NSString).expandingTildeInPath) }

    /// Identifies the login this account reads, so stale data is dropped when it changes.
    var loginID: String {
        switch provider {
        case .claudeCode: return claudeKeychainService
        case .codex, .cursor, .gemini: return "\(provider.rawValue):\(folderURL.standardizedFileURL.path)"
        }
    }

    /// Claude Code stores each config folder's login under its own Keychain item,
    /// suffixed with a hash of the folder's absolute path.
    var claudeKeychainService: String {
        guard !configDir.isEmpty else { return "Claude Code-credentials" }
        var path = (configDir as NSString).expandingTildeInPath
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        let hex = SHA256.hash(data: Data(path.utf8)).map { String(format: "%02x", $0) }.joined()
        return "Claude Code-credentials-\(hex.prefix(8))"
    }
}
