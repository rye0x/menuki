import AppKit

/// The commands that set up one login, for the user to copy and run in Terminal themselves.
/// Menuki never runs them and never changes the user's files.
struct LoginSetup: Equatable {
    let provider: Provider
    /// Empty means the provider's default folder.
    let configDir: String

    init(provider: Provider, configDir: String) {
        self.provider = provider
        self.configDir = configDir
    }

    /// "Work" → ~/.claude-work. Nil when the name has no letters or digits to make a folder name from.
    init?(provider: Provider, accountName: String) {
        let slug = Self.slug(accountName)
        guard !slug.isEmpty else { return nil }
        self.init(provider: provider, configDir: "~/\(provider.extraFolderPrefix)\(slug)")
    }

    /// Lowercase letters, digits and single dashes: "My Work!" → "my-work".
    static func slug(_ name: String) -> String {
        let allowed = Set("abcdefghijklmnopqrstuvwxyz0123456789")
        let mapped = name.lowercased().map { allowed.contains($0) ? $0 : "-" }
        return String(mapped).split(separator: "-").joined(separator: "-")
    }

    var displayPath: String { configDir.isEmpty ? provider.defaultFolder : configDir }

    /// The folder as the shell writes it: "$HOME/.claude-work" inside the home folder, so it reads the same
    /// for every user; the full path, quoted, anywhere else.
    private var shellFolder: String {
        guard displayPath.hasPrefix("~/") else { return shellQuoted((displayPath as NSString).expandingTildeInPath) }
        return "\"$HOME/\(displayPath.dropFirst(2))\""
    }

    /// The shortcut's name: `claude-work` for ~/.claude-work. Nil for the default folder, which uses the plain
    /// command, and for a folder that doesn't follow that naming.
    var shortcutName: String? {
        let prefix = "~/\(provider.extraFolderPrefix)"
        guard configDir.hasPrefix(prefix) else { return nil }
        let suffix = configDir.dropFirst(prefix.count)
        guard !suffix.isEmpty, Self.slug(String(suffix)) == suffix else { return nil }
        return "\(provider.command)-\(suffix)"
    }

    /// The line that defines the shortcut in a shell profile.
    var aliasLine: String? {
        shortcutName.map { "alias \($0)='\(provider.configEnvVar)=\(shellFolder) \(provider.command)'" }
    }

    /// Adds the shortcut to `profile` and loads it into the open Terminal window.
    func addShortcutCommands(to profile: ShellProfile) -> String? {
        guard let aliasLine else { return nil }
        let escaped = aliasLine.replacingOccurrences(of: "\"", with: "\\\"").replacingOccurrences(of: "$", with: "\\$")
        return "echo \"\(escaped)\" >> \(profile.displayPath)\nsource \(profile.displayPath)"
    }

    /// What to run to sign in: the shortcut when there is one, otherwise the tool with its folder spelled out.
    var signInCommand: String {
        let tool = shortcutName ?? (configDir.isEmpty ? provider.command : "\(provider.configEnvVar)=\(shellFolder) \(provider.command)")
        return provider.signInArguments.isEmpty ? tool : "\(tool) \(provider.signInArguments)"
    }
}

/// Single quotes for the shell, with any single quote inside escaped.
func shellQuoted(_ text: String) -> String {
    "'" + text.replacingOccurrences(of: "'", with: #"'\''"#) + "'"
}

/// The file the user's shell reads when a Terminal window opens. Menuki only reads it, to show
/// whether a shortcut is already there.
struct ShellProfile: Equatable {
    let url: URL

    /// ~/.zshrc for zsh, ~/.bash_profile for bash. Nil for other shells, which get the line to add by hand.
    static func forShell(_ shellPath: String, home: String = NSHomeDirectory()) -> ShellProfile? {
        switch (shellPath as NSString).lastPathComponent {
        case "zsh": return ShellProfile(url: URL(fileURLWithPath: "\(home)/.zshrc"))
        case "bash": return ShellProfile(url: URL(fileURLWithPath: "\(home)/.bash_profile"))
        default: return nil
        }
    }

    /// The user's own shell, from the account database: apps opened from Finder don't get $SHELL.
    static var current: ShellProfile? {
        guard let entry = getpwuid(getuid()), let shell = entry.pointee.pw_shell else { return nil }
        return forShell(String(cString: shell))
    }

    var displayPath: String { "~/" + url.lastPathComponent }

    /// Whether the file already defines `command` as an alias or a function, whatever it points to.
    func defines(_ command: String) -> Bool {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return false }
        let name = NSRegularExpression.escapedPattern(for: command)
        let pattern = #"(?m)^\s*(alias\s+\#(name)=|function\s+\#(name)\b|\#(name)\s*\(\s*\))"#
        return text.range(of: pattern, options: .regularExpression) != nil
    }
}

/// Opens Terminal with nothing typed, for the user to paste a command into.
func openTerminal() {
    guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else { return }
    NSWorkspace.shared.openApplication(at: terminal, configuration: .init())
}
