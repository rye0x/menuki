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

    /// "Work" → ~/.claude-work. Nil when the name has no letters or digits to make a folder name
    /// from, or the tool keeps only one login.
    init?(provider: Provider, accountName: String) {
        let slug = Self.slug(accountName)
        guard provider.supportsSeveralLogins, !slug.isEmpty else { return nil }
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

    /// What to run to sign in: the shortcut when there is one and `usesShortcut`, otherwise the tool with its
    /// folder spelled out, which works whatever the user's shortcuts do.
    func signInCommand(usesShortcut: Bool = true) -> String {
        let spelledOut = configDir.isEmpty ? provider.command : "\(provider.configEnvVar)=\(shellFolder) \(provider.command)"
        let tool = usesShortcut ? (shortcutName ?? spelledOut) : spelledOut
        return provider.signInArguments.isEmpty ? tool : "\(tool) \(provider.signInArguments)"
    }

    /// Whether `profile` has this login's shortcut, and whether it opens this login's folder.
    func shortcutState(in profile: ShellProfile?, home: String = NSHomeDirectory()) -> ShortcutState {
        guard let name = shortcutName, let definition = profile?.definition(of: name) else { return .missing }
        let opened = folderOpened(by: definition, home: home)
        // Only ~/… folders get a shortcut name, so the folder is always under home here.
        let wanted = standardized(home + displayPath.dropFirst())
        let shown = opened.hasPrefix(home + "/") ? "~" + opened.dropFirst(home.count) : opened
        return opened == wanted ? .ready : .opensOtherFolder(shown)
    }

    /// The folder a shortcut points the tool at: the value it gives the folder variable, with $HOME or ~
    /// filled in, or the tool's default folder when it sets none (or clears it, as `env -u` does).
    func folderOpened(by definition: String, home: String) -> String {
        let variable = NSRegularExpression.escapedPattern(for: provider.configEnvVar)
        let pattern = #"\b\#(variable)=(?:"([^"]*)"|([^\s'";]+))"#
        guard let regex = try? NSRegularExpression(pattern: pattern),
              let match = regex.firstMatch(in: definition, range: NSRange(definition.startIndex..., in: definition)),
              let range = [1, 2].lazy.compactMap({ Range(match.range(at: $0), in: definition) }).first
        else { return standardized(home + provider.defaultFolder.dropFirst()) }
        var value = String(definition[range])
        for prefix in ["${HOME}", "$HOME", "~"] where value.hasPrefix(prefix) {
            value = home + value.dropFirst(prefix.count)
            break
        }
        return standardized(value)
    }

    private func standardized(_ path: String) -> String {
        var path = path
        while path.count > 1 && path.hasSuffix("/") { path.removeLast() }
        return path
    }
}

/// A login's shortcut in the user's shell profile.
enum ShortcutState: Equatable {
    case missing
    case ready
    /// The command exists but opens another folder, given as ~/… where it can be.
    case opensOtherFolder(String)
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
    func defines(_ command: String) -> Bool { definition(of: command) != nil }

    /// How the file defines `command`: an alias's line, or a function from its name to its closing brace.
    func definition(of command: String) -> String? {
        guard let text = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let name = NSRegularExpression.escapedPattern(for: command)
        let pattern = #"(?m)^[ \t]*(?:alias[ \t]+\#(name)=.*$|(?:function[ \t]+\#(name)\b|\#(name)[ \t]*\([ \t]*\))[^}]*\}?)"#
        return text.range(of: pattern, options: .regularExpression).map { String(text[$0]) }
    }
}

/// Opens Terminal with nothing typed, for the user to paste a command into.
func openTerminal() {
    guard let terminal = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else { return }
    NSWorkspace.shared.openApplication(at: terminal, configuration: .init())
}
