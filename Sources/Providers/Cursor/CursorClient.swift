import Foundation

let CURSOR_USAGE_URL = URL(string: "https://api2.cursor.sh/aiserver.v1.DashboardService/GetCurrentPeriodUsage")!
let CURSOR_AUTH_FILE = "auth.json"
/// The entry Grok Build's command-line tool keeps a Cursor sign-in under. The same file can also hold an
/// xAI sign-in, under another key, which must never be sent to Cursor.
let CURSOR_SESSION_KEY = "cursor::session"
/// Shown when the login names no email.
let CURSOR_UNNAMED_LOGIN = "Cursor account"
/// Accounts merged with X and Grok have a weekly allowance; the others follow a monthly billing cycle.
let CURSOR_LONGEST_WEEK_SECONDS: TimeInterval = 8 * 86_400

/// The parts of Grok Build's auth.json Menuki reads. Cursor became Grok Build in November 2026.
struct CursorAuth {
    let accessToken: String
    let email: String?
    let expiresAt: Date?
}

func readCursorAuth(in folder: URL) throws -> CursorAuth {
    let folderName = (folder.path as NSString).abbreviatingWithTildeInPath
    guard let data = FileManager.default.contents(atPath: folder.appendingPathComponent(CURSOR_AUTH_FILE).path),
          let logins = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let session = logins[CURSOR_SESSION_KEY] as? [String: Any],
          let token = session["key"] as? String,
          let claims = jwtClaims(token)
    else { throw UsageError.notSignedIn(tool: Provider.cursor.tag, folder: folderName) }
    return CursorAuth(accessToken: token,
                      email: session["email"] as? String ?? claims["email"] as? String,
                      expiresAt: number(claims["exp"]).map(Date.init(timeIntervalSince1970:)))
}

// MARK: - Usage response

/// Cursor writes some numbers as text, such as "1764547200000".
private func number(_ value: Any?) -> Double? {
    let parsed = (value as? NSNumber)?.doubleValue ?? (value as? String).flatMap(Double.init)
    return parsed.flatMap { $0.isFinite ? $0 : nil }
}

private func millisecondsDate(_ value: Any?) -> Date? {
    number(value).map { Date(timeIntervalSince1970: $0 / 1000) }
}

/// The share of a budget that is used, from what was spent or, failing that, from what remains.
private func budgetPercent(limit: Any?, used: Any?, remaining: Any?) -> Double? {
    guard let limit = number(limit), limit > 0,
          let used = number(used) ?? number(remaining).map({ limit - $0 }) else { return nil }
    return max(used, 0) / limit * 100
}

func parseCursorUsage(_ data: Data) throws -> [UsageWindow] {
    guard let usage = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw UsageError.badResponse }
    guard usage["enabled"] as? Bool != false, let plan = usage["planUsage"] as? [String: Any] else {
        throw UsageError.noPlan(tool: Provider.cursor.tag)
    }
    guard let total = number(plan["totalPercentUsed"])
            ?? budgetPercent(limit: plan["limit"], used: plan["totalSpend"], remaining: plan["remaining"])
    else { throw UsageError.badResponse }

    let start = millisecondsDate(usage["billingCycleStart"]), end = millisecondsDate(usage["billingCycleEnd"])
    let isWeekly = start.flatMap { end?.timeIntervalSince($0) }.map { $0 <= CURSOR_LONGEST_WEEK_SECONDS } ?? false
    let title = isWeekly ? "Current week" : "Current month"
    var windows = [UsageWindow(id: "plan", kind: isWeekly ? .weekly : .monthly, title: title, percent: total, resetsAt: end)]

    // A weekly allowance is one pool, so its split by model isn't a limit of its own.
    if !isWeekly, let own = number(plan["autoPercentUsed"]), let others = number(plan["apiPercentUsed"]) {
        windows.append(UsageWindow(id: "pool_cursor", kind: .other, title: "\(title) (Cursor)", percent: own, resetsAt: end))
        windows.append(UsageWindow(id: "pool_other", kind: .other, title: "\(title) (Other)", percent: others, resetsAt: end))
    }
    if !isWeekly, let spend = usage["spendLimitUsage"] as? [String: Any],
       let percent = budgetPercent(limit: spend["individualLimit"], used: spend["individualUsed"], remaining: spend["individualRemaining"]) {
        windows.append(UsageWindow(id: "spend", kind: .other, title: "On-demand spend", percent: percent, resetsAt: end))
    }
    return sortedWindows(windows)
}

func fetchCursorUsage(for account: AccountConfig) async throws -> FetchResult {
    let auth = try readCursorAuth(in: account.folderURL)
    if let expiresAt = auth.expiresAt, expiresAt <= .now {
        throw UsageError.tokenExpired(tool: account.provider.toolName, folder: account.folderDisplayName)
    }
    var request = URLRequest(url: CURSOR_USAGE_URL, timeoutInterval: REQUEST_TIMEOUT)
    request.httpMethod = "POST"
    request.httpBody = Data("{}".utf8)
    request.setValue("application/json", forHTTPHeaderField: "Content-Type")
    request.setValue("1", forHTTPHeaderField: "Connect-Protocol-Version")
    request.setValue("Bearer \(auth.accessToken)", forHTTPHeaderField: "Authorization")
    let (data, response) = try await URLSession.shared.data(for: request)
    return try usageResult(response, account: account) {
        .success(plan: nil, windows: try parseCursorUsage(data))
    }
}
