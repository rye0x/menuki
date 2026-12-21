import Foundation

/// A usage source. To add one: a case here (with its logo, folders and sign-in command), a client under
/// Sources/Providers/<Name>/, and a branch in `fetchUsage` and `readReplies`. Settings and the setup guide
/// list every case on their own.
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

    /// The command that starts the tool in Terminal.
    var command: String {
        switch self {
        case .claudeCode: return "claude"
        case .codex: return "codex"
        }
    }

    /// The environment variable that points the tool at another config folder.
    var configEnvVar: String {
        switch self {
        case .claudeCode: return "CLAUDE_CONFIG_DIR"
        case .codex: return "CODEX_HOME"
        }
    }

    /// Added to the command to sign in: Codex has a login command, Claude Code asks when it opens.
    var signInArguments: String {
        switch self {
        case .claudeCode: return ""
        case .codex: return "login"
        }
    }

    /// One short line on what happens after the sign-in command runs.
    var signInHint: String {
        switch self {
        case .claudeCode: return "Type /login if Claude Code doesn't ask."
        case .codex: return "Your browser opens to sign in."
        }
    }

    /// The file inside a folder that shows the tool has been signed in there.
    var loginMarkerFile: String {
        switch self {
        case .claudeCode: return ".claude.json"
        case .codex: return "auth.json"
        }
    }
}
