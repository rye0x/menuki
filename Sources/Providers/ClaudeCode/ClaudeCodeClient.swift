import Foundation

/// `security` exits with this when the Keychain has no such item.
let SECURITY_ITEM_NOT_FOUND: Int32 = 44
let CLAUDE_USAGE_URL = URL(string: "https://api.anthropic.com/api/oauth/usage")!

struct ClaudeCredentials {
    let accessToken: String
    let expiresAt: Date
    let plan: String?
}

func readClaudeCredentials(for account: AccountConfig) throws -> ClaudeCredentials {
    let notSignedIn = UsageError.notSignedIn(tool: account.provider.toolName, folder: account.folderDisplayName)
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
    process.arguments = ["find-generic-password", "-s", account.claudeKeychainService, "-w"]
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    try process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    if process.terminationStatus == SECURITY_ITEM_NOT_FOUND { throw notSignedIn }
    guard process.terminationStatus == 0 else { throw UsageError.keychainDenied }
    guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let oauth = json["claudeAiOauth"] as? [String: Any],
          let token = oauth["accessToken"] as? String
    else { throw notSignedIn }
    let expiresMs = (oauth["expiresAt"] as? NSNumber)?.doubleValue ?? 0
    return ClaudeCredentials(accessToken: token,
                             expiresAt: Date(timeIntervalSince1970: expiresMs / 1000),
                             plan: oauth["subscriptionType"] as? String)
}

/// Claude's window keys, as titles and kinds. Unknown keys still show, with a title made from the key.
private func claudeWindow(id: String, percent: Double, resetsAt: Date?) -> UsageWindow {
    let (kind, title): (WindowKind, String) = switch id {
    case "five_hour": (.session, "Current session")
    case "seven_day": (.weekly, "Current week")
    case "seven_day_opus": (.other, "Current week (Opus)")
    case "seven_day_sonnet": (.other, "Current week (Sonnet)")
    default: (.other, id.replacingOccurrences(of: "_", with: " ").capitalized)
    }
    return UsageWindow(id: id, kind: kind, title: title, percent: percent, resetsAt: resetsAt)
}

/// Any top-level object carrying a `utilization` is a limit window, so new windows show up automatically.
func parseClaudeWindows(_ data: Data) throws -> [UsageWindow] {
    guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        throw UsageError.badResponse
    }
    return sortedWindows(json.compactMap { key, value -> UsageWindow? in
        guard let window = value as? [String: Any],
              let percent = (window["utilization"] as? NSNumber)?.doubleValue else { return nil }
        return claudeWindow(id: key, percent: percent, resetsAt: parseDate(window["resets_at"]))
    })
}

func fetchClaudeUsage(for account: AccountConfig) async throws -> FetchResult {
    let credentials = try await Task.detached { try readClaudeCredentials(for: account) }.value
    guard credentials.expiresAt > .now else {
        throw UsageError.tokenExpired(tool: account.provider.toolName, folder: account.folderDisplayName)
    }
    var request = URLRequest(url: CLAUDE_USAGE_URL, timeoutInterval: REQUEST_TIMEOUT)
    request.setValue("Bearer \(credentials.accessToken)", forHTTPHeaderField: "Authorization")
    request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
    let (data, response) = try await URLSession.shared.data(for: request)
    return try usageResult(response, account: account) {
        .success(plan: credentials.plan, windows: try parseClaudeWindows(data))
    }
}
