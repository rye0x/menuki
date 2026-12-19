import Foundation

/// A usage source. To add one: a case here, a client under Sources/Providers/<Name>/,
/// and a branch in `fetchUsage` and `readReplies`.
enum Provider: String, Codable, CaseIterable, Identifiable {
    case claudeCode, codex

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .claudeCode: return "Claude Code"
        case .codex: return "Codex (ChatGPT)"
        }
    }

    /// Short tag shown on each account card, so the service is clear without opening Settings.
    var tag: String {
        switch self {
        case .claudeCode: return "Claude"
        case .codex: return "ChatGPT"
        }
    }

    /// The command-line tool whose login Menuki reuses.
    var toolName: String {
        switch self {
        case .claudeCode: return "Claude Code"
        case .codex: return "Codex"
        }
    }

    var logo: BrandLogo {
        switch self {
        case .claudeCode: return .claude
        case .codex: return .openai
        }
    }

    /// Where the tool keeps its login when no other folder is set.
    var defaultFolder: String {
        switch self {
        case .claudeCode: return "~/.claude"
        case .codex: return "~/.codex"
        }
    }

    /// Extra logins live in sibling folders such as ~/.claude-work or ~/.codex-work.
    var extraFolderPrefix: String { String(defaultFolder.dropFirst(2)) + "-" }

    /// The file inside a folder that shows the tool has been signed in there.
    var loginMarkerFile: String {
        switch self {
        case .claudeCode: return ".claude.json"
        case .codex: return "auth.json"
        }
    }
}
