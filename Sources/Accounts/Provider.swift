import Foundation

/// A usage source. To add one: a case here (with its logo, folders and sign-in command), a client under
/// Sources/Providers/<Name>/, and a branch in `fetchUsage` and `readReplies`. Settings and the setup guide
/// list every case on their own.
enum Provider: String, Codable, CaseIterable, Identifiable {
    case claudeCode, codex, cursor, gemini

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .claudeCode: return "Claude Code"
        case .codex: return "Codex (ChatGPT)"
        case .cursor: return "Cursor"
        case .gemini: return "Gemini"
        }
    }

    /// Short tag shown on each account card, so the service is clear without opening Settings.
    var tag: String {
        switch self {
        case .claudeCode: return "Claude"
        case .codex: return "ChatGPT"
        case .cursor: return "Cursor"
        case .gemini: return "Gemini"
        }
    }

    /// The command-line tool whose login Menuki reuses.
    var toolName: String {
        switch self {
        case .claudeCode: return "Claude Code"
        case .codex: return "Codex"
        case .cursor: return "Grok Build"
        case .gemini: return "Antigravity"
        }
    }

    var logo: BrandLogo {
        switch self {
        case .claudeCode: return .claude
        case .codex: return .openai
        case .cursor: return .cursor
        case .gemini: return .gemini
        }
    }

    /// Where the tool keeps its login when no other folder is set.
    var defaultFolder: String {
        switch self {
        case .claudeCode: return "~/.claude"
        case .codex: return "~/.codex"
        case .cursor: return "~/.grok"
        case .gemini: return "~/.gemini/antigravity-cli"
        }
    }

    /// Extra logins live in sibling folders such as ~/.claude-work or ~/.codex-work.
    var extraFolderPrefix: String { String(defaultFolder.dropFirst(2)) + "-" }

    /// The command that starts the tool in Terminal.
    var command: String {
        switch self {
        case .claudeCode: return "claude"
        case .codex: return "codex"
        case .cursor: return "grok"
        case .gemini: return "agy"
        }
    }

    /// The environment variable that points the tool at another config folder. Empty when it has none.
    var configEnvVar: String {
        switch self {
        case .claudeCode: return "CLAUDE_CONFIG_DIR"
        case .codex: return "CODEX_HOME"
        case .cursor: return "GROK_HOME"
        case .gemini: return ""
        }
    }

    /// Added to the command to sign in: Claude Code asks when it opens, the others have a login command.
    var signInArguments: String {
        switch self {
        case .claudeCode: return ""
        case .codex: return "login"
        case .cursor: return "login"
        case .gemini: return "login"
        }
    }

    /// One short line on what happens after the sign-in command runs.
    var signInHint: String {
        switch self {
        case .claudeCode: return "Type /login if Claude Code doesn't ask."
        case .codex: return "Your browser opens to sign in."
        case .cursor: return "Cursor is now called Grok Build, so its command is `grok`. Sign in with your Cursor account."
        case .gemini: return "Sign in with Google in your browser. Needs \(ANTIGRAVITY_REQUIREMENT). Menuki then runs `agy usage --json` to read your limits."
        }
    }

    /// The file inside a folder that shows the tool has been signed in there.
    var loginMarkerFile: String {
        switch self {
        case .claudeCode: return ".claude.json"
        case .codex: return "auth.json"
        case .cursor: return "auth.json"
        case .gemini: return "settings.json"
        }
    }

    /// Whether the tool keeps a history on this Mac that Menuki can add up for the 7-day stats.
    var hasLocalHistory: Bool { self == .claudeCode || self == .codex }

    /// Built from recorded responses, but not yet checked with a real account.
    var isBeta: Bool { self == .cursor || self == .gemini }

    /// Whether the tool can keep another account's login in a folder of its own.
    var supportsSeveralLogins: Bool { !configEnvVar.isEmpty }
}
