import Foundation

let CODEX_USAGE_URL = URL(string: "https://chatgpt.com/backend-api/wham/usage")!
let CODEX_AUTH_FILE = "auth.json"
let ONE_DAY_SECONDS = 86_400
let ONE_WEEK_SECONDS = 604_800

/// The parts of Codex's auth.json Menuki reads. Codex writes it on `codex login`.
struct CodexAuth {
    let accessToken: String
    let accountID: String?
    let email: String?
    let expiresAt: Date?
}

private struct CodexAuthFile: Decodable {
    struct Tokens: Decodable {
        let accessToken: String?
        let accountId: String?
        let idToken: String?
    }

    let tokens: Tokens?
}

func readCodexAuth(in folder: URL) throws -> CodexAuth {
    let folderName = (folder.path as NSString).abbreviatingWithTildeInPath
    let notSignedIn = UsageError.notSignedIn(tool: Provider.codex.toolName, folder: folderName)
    guard let data = FileManager.default.contents(atPath: folder.appendingPathComponent(CODEX_AUTH_FILE).path)
    else { throw notSignedIn }
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    guard let tokens = try? decoder.decode(CodexAuthFile.self, from: data).tokens,
          let accessToken = tokens.accessToken else { throw notSignedIn }
    let accessClaims = jwtClaims(accessToken)
    return CodexAuth(accessToken: accessToken,
                     accountID: tokens.accountId,
                     email: tokens.idToken.flatMap(jwtClaims)?["email"] as? String,
                     expiresAt: (accessClaims?["exp"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) })
}

/// The claims of a JSON Web Token, read without checking its signature: only for display and expiry.
func jwtClaims(_ token: String) -> [String: Any]? {
    let parts = token.split(separator: ".")
    guard parts.count >= 2 else { return nil }
    var payload = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
    payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
    guard let data = Data(base64Encoded: payload) else { return nil }
    return try? JSONSerialization.jsonObject(with: data) as? [String: Any]
}

// MARK: - Usage response

/// The fields of `GET /wham/usage` Menuki reads. Field names follow the Codex CLI's own models.
struct CodexUsageResponse: Decodable {
    struct Window: Decodable {
        let usedPercent: Double
        let limitWindowSeconds: Int?
        let resetAt: Double?
    }

    struct RateLimit: Decodable {
        let primaryWindow: Window?
        let secondaryWindow: Window?
    }

    let planType: String?
    let rateLimit: RateLimit?
}

/// Codex names its windows primary and secondary; their length says which is the session and which the week.
func codexWindow(_ window: CodexUsageResponse.Window, id: String) -> UsageWindow {
    let seconds = window.limitWindowSeconds ?? 0
    let (kind, title): (WindowKind, String) = switch seconds {
    case 1...ONE_DAY_SECONDS: (.session, "Current session")
    case ONE_WEEK_SECONDS: (.weekly, "Current week")
    default: (.other, seconds > 0 ? "\(seconds / ONE_DAY_SECONDS)-day window" : "Usage window")
    }
    return UsageWindow(id: id, kind: kind, title: title, percent: window.usedPercent,
                       resetsAt: window.resetAt.map { Date(timeIntervalSince1970: $0) })
}

func parseCodexUsage(_ data: Data) throws -> (plan: String?, windows: [UsageWindow]) {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    guard let usage = try? decoder.decode(CodexUsageResponse.self, from: data) else { throw UsageError.badResponse }
    let windows = [("primary", usage.rateLimit?.primaryWindow), ("secondary", usage.rateLimit?.secondaryWindow)]
        .compactMap { id, window in window.map { codexWindow($0, id: id) } }
    return (usage.planType, sortedWindows(windows))
}

func fetchCodexUsage(for account: AccountConfig, renew: (AccountConfig) async throws -> Void = renewLogin) async throws -> FetchResult {
    let auth = try await currentLogin(for: account, expiresAt: \.expiresAt, renew: renew) {
        try readCodexAuth(in: account.folderURL)
    }
    var request = URLRequest(url: CODEX_USAGE_URL, timeoutInterval: REQUEST_TIMEOUT)
    request.setValue("Bearer \(auth.accessToken)", forHTTPHeaderField: "Authorization")
    if let accountID = auth.accountID { request.setValue(accountID, forHTTPHeaderField: "chatgpt-account-id") }
    let (data, response) = try await URLSession.shared.data(for: request)
    return try usageResult(response, account: account) {
        let usage = try parseCodexUsage(data)
        return .success(plan: usage.plan, windows: usage.windows, loginExpiresAt: auth.expiresAt)
    }
}
