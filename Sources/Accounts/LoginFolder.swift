import Foundation

/// A tool's config folder on this Mac, with the email signed in there.
struct LoginFolder: Identifiable, Hashable {
    let provider: Provider
    /// Empty means the provider's default folder.
    let configDir: String
    let email: String?

    var id: String { "\(provider.rawValue):\(configDir)" }
    var displayPath: String { configDir.isEmpty ? provider.defaultFolder : configDir }

    init(provider: Provider, configDir: String) {
        self.provider = provider
        self.configDir = configDir
        email = Self.signedInEmail(provider: provider, configDir: configDir)
    }

    init(provider: Provider, configDir: String, email: String?) {
        self.provider = provider
        self.configDir = configDir
        self.email = email
    }

    /// The default folder plus every sibling folder the tool has been signed in to.
    static func detectAll(for provider: Provider) -> [LoginFolder] {
        guard !Demo.isEnabled else { return Demo.folders.filter { $0.provider == provider } }
        guard provider.supportsSeveralLogins else { return [LoginFolder(provider: provider, configDir: "")] }
        let home = NSHomeDirectory()
        let entries = (try? FileManager.default.contentsOfDirectory(atPath: home)) ?? []
        let extra = entries
            .filter { $0.hasPrefix(provider.extraFolderPrefix) }
            .filter { FileManager.default.fileExists(atPath: "\(home)/\($0)/\(provider.loginMarkerFile)") }
            .sorted()
            .map { "~/\($0)" }
        return ([""] + extra).map { LoginFolder(provider: provider, configDir: $0) }
    }

    /// Folders that hold a login, for creating accounts on first run.
    static func signedIn(for provider: Provider) -> [LoginFolder] {
        detectAll(for: provider).filter { $0.email != nil }
    }

    static func signedInEmail(provider: Provider, configDir: String) -> String? {
        switch provider {
        case .claudeCode: return claudeEmail(configDir: configDir)
        case .codex: return codexEmail(configDir: configDir)
        case .cursor: return cursorEmail(configDir: configDir)
        case .gemini: return geminiAccount
        }
    }

    /// Claude Code keeps the signed-in account in .claude.json: ~/.claude.json for the default folder.
    private static func claudeEmail(configDir: String) -> String? {
        let home = NSHomeDirectory()
        let path = configDir.isEmpty ? "\(home)/.claude.json" : "\((configDir as NSString).expandingTildeInPath)/.claude.json"
        guard let data = FileManager.default.contents(atPath: path),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let account = json["oauthAccount"] as? [String: Any] else { return nil }
        return account["emailAddress"] as? String
    }

    private static func codexEmail(configDir: String) -> String? {
        try? readCodexAuth(in: folderURL(.codex, configDir: configDir)).email
    }

    private static func cursorEmail(configDir: String) -> String? {
        guard let auth = try? readCursorAuth(in: folderURL(.cursor, configDir: configDir)) else { return nil }
        return auth.email ?? CURSOR_UNNAMED_LOGIN
    }

    /// Antigravity's login is in the Keychain, so this only tells that the tool is installed and was opened here;
    /// checking usage finds out whether it's signed in.
    private static var geminiAccount: String? {
        let folder = folderURL(.gemini, configDir: "").path
        return findAntigravity() != nil && FileManager.default.fileExists(atPath: folder) ? GEMINI_UNNAMED_LOGIN : nil
    }

    private static func folderURL(_ provider: Provider, configDir: String) -> URL {
        let folder = configDir.isEmpty ? provider.defaultFolder : configDir
        return URL(fileURLWithPath: (folder as NSString).expandingTildeInPath)
    }
}
