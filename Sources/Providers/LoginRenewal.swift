import Foundation

/// Claude Code before this could quit before saving a renewed login, which signed the user out.
let CLAUDE_RENEWAL_MIN_VERSION = "2.1.317"
let RENEWAL_TIMEOUT: TimeInterval = 60
private let VERSION_TIMEOUT: TimeInterval = 10
/// Claude Code renews a login during its last five minutes and leaves it alone before that. Renewing then, not after
/// it ends, means an idle session rarely gets to hold an expired login; half a minute allows for clock differences.
let RENEWAL_LEAD: TimeInterval = 4.5 * 60

/// Logins last hours, and only the tool that made one may renew it: each renewal replaces the saved login, so a
/// second program doing it could sign the user out. Menuki therefore runs a command of the tool's own that uses
/// no quota and renews an expired login on the way.
struct LoginRenewal {
    /// The service the login is for, to check for a connection first.
    let service: URL
    let locations: [String]
    let arguments: [String]
    var conversation: ToolConversation?
    var minVersion: String?
    /// In the login's folder while one of the tool's sessions renews the login. Others then give up without a word.
    var lockName: String?
}

extension Provider {
    /// Nil when the tool has no command known to renew a login without using quota.
    var loginRenewal: LoginRenewal? {
        switch self {
        case .claudeCode:
            return LoginRenewal(service: URL(string: "https://api.anthropic.com")!,
                                locations: ["~/.local/bin/claude", "~/.claude/local/claude", "/opt/homebrew/bin/claude", "/usr/local/bin/claude"],
                                arguments: ["auth", "status"], minVersion: CLAUDE_RENEWAL_MIN_VERSION,
                                lockName: ".oauth_refresh.lock")
        case .codex:
            return LoginRenewal(service: URL(string: "https://chatgpt.com")!,
                                locations: ["~/.local/bin/codex", "/opt/homebrew/bin/codex", "/usr/local/bin/codex"],
                                arguments: ["app-server"], conversation: CODEX_RENEWAL)
        case .cursor, .gemini: return nil
        }
    }
}

/// Codex's documented protocol for other apps. Waiting for the answer to request 2 lets it finish saving the login.
private let CODEX_RENEWAL = ToolConversation(input: """
    {"id":1,"method":"initialize","params":{"clientInfo":{"name":"menuki","title":"Menuki","version":"1"}}}
    {"method":"initialized"}
    {"id":2,"method":"account/read","params":{"refreshToken":true}}

    """, reply: #""id":2"#)

/// The account's login, renewed first if it has expired or is about to.
func currentLogin<Login>(for account: AccountConfig, expiresAt: (Login) -> Date?, renew: (AccountConfig) async throws -> Void,
                         read: @escaping () throws -> Login) async throws -> Login {
    func isExpired(_ login: Login, within lead: TimeInterval = 0) -> Bool {
        expiresAt(login).map { $0 <= .now.addingTimeInterval(lead) } ?? false
    }
    let saved = try await Task.detached { try read() }.value
    guard isExpired(saved, within: RENEWAL_LEAD) else { return saved }
    let wasLocked = isLoginLocked(for: account)
    do {
        try await renew(account)
    } catch where !isExpired(saved) {
        return saved
    }
    let renewed = try await Task.detached { try read() }.value
    guard isExpired(renewed) else { return renewed }
    let tool = account.provider.toolName
    // Checked on both sides, because the session may let go in between.
    if wasLocked || isLoginLocked(for: account) { throw UsageError.loginInUse(tool: tool) }
    throw UsageError.tokenExpired(tool: tool, folder: account.folderDisplayName)
}

/// Whether one of the tool's own sessions is holding the login to renew it. A session that was open when the Mac went
/// to sleep can hold it for hours. Menuki only looks: renewing anyway could sign the user out.
func isLoginLocked(for account: AccountConfig) -> Bool {
    guard let name = account.provider.loginRenewal?.lockName else { return false }
    return FileManager.default.fileExists(atPath: account.folderURL.appendingPathComponent(name).path)
}

/// Asks the account's tool to renew its login. Whether that worked shows in the login itself, not here.
func renewLogin(for account: AccountConfig) async throws {
    guard let renewal = account.provider.loginRenewal, let tool = findTool(in: renewal.locations) else { return }
    try await checkConnection(to: renewal.service)
    try await Task.detached { try runRenewal(renewal, with: tool, for: account) }.value
}

func runRenewal(_ renewal: LoginRenewal, with tool: URL, for account: AccountConfig) throws {
    if let minVersion = renewal.minVersion {
        let version = try runTool(tool, arguments: ["--version"], timeout: VERSION_TIMEOUT)
        guard isVersion(version.output, atLeast: minVersion) else { return }
    }
    // The default folder must stay unnamed: Claude Code keeps a named one's login somewhere else.
    let environment = account.configDir.isEmpty ? [:] : [account.provider.configEnvVar: account.folderURL.path]
    _ = try runTool(tool, arguments: renewal.arguments, environment: environment,
                    conversation: renewal.conversation, timeout: RENEWAL_TIMEOUT)
}

/// Reads versions printed like "2.1.356 (Claude Code)".
private func isVersion(_ output: Data, atLeast minimum: String) -> Bool {
    guard let version = String(decoding: output, as: UTF8.self).split(whereSeparator: \.isWhitespace).first else { return false }
    return version == minimum || isNewer(String(version), than: minimum)
}

/// Offline, for example right after the Mac wakes, a renewal can only fail. Throwing the connection's own error
/// makes the next try come within a minute instead of showing an expired login.
private func checkConnection(to service: URL) async throws {
    var request = URLRequest(url: service, timeoutInterval: REQUEST_TIMEOUT)
    request.httpMethod = "HEAD"
    _ = try await URLSession.shared.data(for: request)
}
