import Foundation
import Testing

/// Runs `command` as if pasted into a new Terminal window using `shell`: an interactive shell that reads the
/// user's profile first and expands aliases. HOME is `home`, PATH holds the fake tools, and both tools' folder
/// variables are already set, as a user's environment might. Returns the exit status.
private func paste(_ command: String, into shell: String = "/bin/zsh", home: TempFolder) throws -> Int32 {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: shell)
    process.arguments = startupArguments(for: shell, home: home) + ["-c", command]
    process.environment = ["HOME": home.url.path, "PATH": "\(home.url.path)/bin:/usr/bin:/bin",
                           "CLAUDE_CONFIG_DIR": "/already/set", "CODEX_HOME": "/already/set"]
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    try process.run()
    process.waitUntilExit()
    return process.terminationStatus
}

/// The user's profile only. The system's startup files are skipped: their path_helper puts /usr/local/bin
/// first, which would run a real installed tool instead of the stand-in.
private func startupArguments(for shell: String, home: TempFolder) -> [String] {
    shell.hasSuffix("bash")
        ? ["--rcfile", home.url.appendingPathComponent(".bash_profile").path, "-i"]
        : ["-d", "-i", "-l"]
}

/// Stand-ins for `claude` and `codex` in ~/bin that record the folder they were given and their arguments.
private func installFakeTools(in home: TempFolder) throws {
    for name in Provider.allCases.map(\.command) {
        let tool = try home.write("""
            #!/bin/sh
            echo "CLAUDE=${CLAUDE_CONFIG_DIR-unset} CODEX=${CODEX_HOME-unset} ARGS=$*" > "$HOME/ran.txt"
            """, to: "bin/\(name)")
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
    }
}

private func lastRun(in home: TempFolder) throws -> String {
    try String(contentsOf: home.url.appendingPathComponent("ran.txt"), encoding: .utf8)
}

/// What the fake tool records when it runs with `folder` for `provider`, the other tool's variable untouched.
private func ranWith(_ provider: Provider, folder: String, args: String = "") -> String {
    let claude = provider == .claudeCode ? folder : "/already/set"
    let codex = provider == .codex ? folder : "/already/set"
    return "CLAUDE=\(claude) CODEX=\(codex) ARGS=\(args)\n"
}

@Suite("Login setup")
struct LoginSetupTests {
    @Test("Account names become folder names", arguments: [
        ("Work", "work"), ("My Work!", "my-work"), ("  side  project ", "side-project"), ("Client 2", "client-2"),
        ("ÉQUIPE", "quipe"), ("!!!", ""), ("", ""),
    ])
    func slugs(name: String, expected: String) {
        #expect(LoginSetup.slug(name) == expected)
    }

    @Test("Another account gets a sibling folder and a matching shortcut")
    func extraLogin() throws {
        let claude = try #require(LoginSetup(provider: .claudeCode, accountName: "Work"))
        #expect(claude.configDir == "~/.claude-work")
        #expect(claude.shortcutName == "claude-work")
        let codex = try #require(LoginSetup(provider: .codex, accountName: "Side Project"))
        #expect(codex.configDir == "~/.codex-side-project")
        #expect(codex.shortcutName == "codex-side-project")
    }

    @Test("Every service has what the setup guide needs, so a new one shows up complete", arguments: Provider.allCases)
    func serviceIsComplete(provider: Provider) {
        #expect(!provider.command.isEmpty && !provider.command.contains(" "))
        #expect(provider.configEnvVar.range(of: "^[A-Z_]+$", options: .regularExpression) != nil)
        #expect(!provider.signInHint.isEmpty)
        let others = Provider.allCases.filter { $0 != provider }
        #expect(!others.contains { $0.extraFolderPrefix == provider.extraFolderPrefix || $0.command == provider.command })
    }

    @Test("A name with nothing to make a folder from gives no setup")
    func unusableName() {
        #expect(LoginSetup(provider: .claudeCode, accountName: "!!!") == nil)
    }

    @Test("The shortcut line is the one the README documents")
    func aliasLine() throws {
        let setup = try #require(LoginSetup(provider: .claudeCode, accountName: "Work"))
        #expect(setup.aliasLine == #"alias claude-work='CLAUDE_CONFIG_DIR="$HOME/.claude-work" claude'"#)
    }

    @Test("The default folder signs in with the plain command and needs no shortcut")
    func defaultLogin() {
        let claude = LoginSetup(provider: .claudeCode, configDir: "")
        #expect(claude.shortcutName == nil)
        #expect(claude.aliasLine == nil)
        #expect(claude.signInCommand == "claude")
        #expect(LoginSetup(provider: .codex, configDir: "").signInCommand == "codex login")
    }

    @Test("A folder picked by hand outside the naming gets no shortcut", arguments: [
        "~/Documents/claude", "~/.claude-", "~/.claude-Work", "/Volumes/Backup/.claude-work",
    ])
    func noShortcut(configDir: String) {
        let setup = LoginSetup(provider: .claudeCode, configDir: configDir)
        #expect(setup.shortcutName == nil)
        #expect(setup.aliasLine == nil)
        #expect(setup.addShortcutCommands(to: ShellProfile(url: URL(fileURLWithPath: "/tmp/.zshrc"))) == nil)
    }

    @Test("Pasting the shortcut commands keeps the profile and makes the shortcut work",
          arguments: [("/bin/zsh", ".zshrc"), ("/bin/bash", ".bash_profile")], Provider.allCases)
    func shortcutCommandsWork(shell: (path: String, profile: String), provider: Provider) throws {
        let home = try TempFolder()
        try installFakeTools(in: home)
        let original = "export EDITOR=vim\n"
        let file = try home.write(original, to: shell.profile)
        let profile = try #require(ShellProfile.forShell(shell.path, home: home.url.path))
        let setup = try #require(LoginSetup(provider: provider, accountName: "Work"))
        let commands = try #require(setup.addShortcutCommands(to: profile))

        #expect(try paste(commands, into: shell.path, home: home) == 0)

        let text = try String(contentsOf: file, encoding: .utf8)
        #expect(text == original + (setup.aliasLine ?? "?") + "\n")
        #expect(profile.defines(setup.shortcutName ?? "?"))
        #expect(try paste(setup.signInCommand, into: shell.path, home: home) == 0)
        #expect(try lastRun(in: home) == ranWith(provider, folder: "\(home.url.path)/.\(provider.command)-work",
                                                  args: provider == .codex ? "login" : ""))
    }

    @Test("Without a shortcut, the sign-in command spells out a folder with spaces and quotes")
    func folderOutsideNaming() throws {
        let home = try TempFolder()
        try installFakeTools(in: home)
        let folder = "\(home.url.path)/Mike's Logins/claude"
        let setup = LoginSetup(provider: .claudeCode, configDir: folder)
        #expect(try paste(setup.signInCommand, home: home) == 0)
        #expect(try lastRun(in: home) == ranWith(.claudeCode, folder: folder))
    }

    @Test("Shell quoting survives spaces, quotes and dollar signs")
    func quoting() throws {
        let home = try TempFolder()
        let text = #"it's a "$HOME" `test` \n"#
        #expect(try paste("printf %s \(shellQuoted(text)) > ~/out.txt", home: home) == 0)
        #expect(try String(contentsOf: home.url.appendingPathComponent("out.txt"), encoding: .utf8) == text)
    }
}

@Suite("Shell profile")
struct ShellProfileTests {
    @Test("zsh and bash get their startup file; other shells get none")
    func picksFile() {
        #expect(ShellProfile.forShell("/bin/zsh", home: "/Users/a")?.url.path == "/Users/a/.zshrc")
        #expect(ShellProfile.forShell("/opt/homebrew/bin/bash", home: "/Users/a")?.url.path == "/Users/a/.bash_profile")
        #expect(ShellProfile.forShell("/opt/homebrew/bin/fish", home: "/Users/a") == nil)
        #expect(ShellProfile.forShell("/bin/zsh", home: "/Users/a")?.displayPath == "~/.zshrc")
    }

    @Test("A command already defined any common way is found", arguments: [
        "alias claude-work='CLAUDE_CONFIG_DIR=$HOME/.claude-work claude'",
        "  alias claude-work=\"something else\"",
        "function claude-work { claude }",
        "claude-work() { claude; }",
        "claude-work () { claude; }",
    ])
    func findsDefinition(line: String) throws {
        let home = try TempFolder()
        let profile = ShellProfile(url: try home.write("export A=1\n\(line)\n", to: ".zshrc"))
        #expect(profile.defines("claude-work"))
    }

    @Test("Similar names, comments and missing files don't count", arguments: [
        "alias claude-workspace='x'", "# alias claude-work='x'", "alias claude='x'", "echo claude-work",
    ])
    func ignoresOthers(line: String) throws {
        let home = try TempFolder()
        let profile = ShellProfile(url: try home.write("\(line)\n", to: ".zshrc"))
        #expect(!profile.defines("claude-work"))
        #expect(!ShellProfile(url: home.url.appendingPathComponent("missing")).defines("claude-work"))
    }
}
