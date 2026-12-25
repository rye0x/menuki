import Foundation

/// What a limit window measures, whatever the provider calls it.
enum WindowKind: Int, Comparable {
    case session, weekly, monthly, other

    static func < (lhs: WindowKind, rhs: WindowKind) -> Bool { lhs.rawValue < rhs.rawValue }
}

struct UsageWindow: Identifiable {
    let id: String
    let kind: WindowKind
    let title: String
    let percent: Double
    let resetsAt: Date?
}

/// Last good data is kept when a fetch fails, so a 429 never blanks the panel.
struct AccountState {
    var loginID: String
    var plan: String?
    var windows: [UsageWindow] = []
    var fetchedAt: Date?
    /// The last attempt, whether or not it worked.
    var checkedAt: Date?
    var problem: String?
    /// The problem is a missing or expired login, which Settings → Accounts can fix.
    var isLoginProblem = false
    var nextFetchAllowed: Date = .distantPast
    /// When the login ends, for the services that say so.
    var loginExpiresAt: Date?
    /// The last check failed for a reason that passes by itself, so the next one needn't wait a full interval.
    var retriesEarly = false
    var rateLimitStreak = 0

    func window(for metric: MenuBarMetric) -> UsageWindow? {
        switch metric {
        // A plan counted by the month has no week, so its month stands in.
        case .weekly: return windows.first { $0.kind == .weekly } ?? windows.first { $0.kind == .monthly }
        case .session: return windows.first { $0.kind == .session }
        case .highest: return windows.max { $0.percent < $1.percent }
        }
    }

    func percent(for metric: MenuBarMetric) -> Double? { window(for: metric)?.percent }
}

enum FetchResult {
    case success(plan: String?, windows: [UsageWindow], loginExpiresAt: Date? = nil)
    case rateLimited(retryAfter: TimeInterval?)
    case failure(String, isLoginProblem: Bool = false, passesByItself: Bool = false)
}

enum UsageError: LocalizedError {
    case notSignedIn(tool: String, folder: String)
    case tokenExpired(tool: String, folder: String)
    /// One of the tool's own sessions is renewing the login, so nothing else can.
    case loginInUse(tool: String)
    case noPlan(tool: String)
    case needsTool(String)
    case keychainDenied, http(Int), badResponse

    var errorDescription: String? {
        switch self {
        case .notSignedIn(let tool, let folder): return "No \(tool) login in \(folder)."
        case .tokenExpired(let tool, let folder): return "Login expired. Open \(tool) for \(folder) once."
        case .loginInUse(let tool):
            return "An open \(tool) session is renewing this login. Trying again every minute. If this stays, send a message in that session."
        case .noPlan(let tool): return "No active \(tool) plan on this account."
        case .needsTool(let tool): return "Install or update \(tool)."
        case .keychainDenied: return "Keychain access was denied."
        case .http(let code): return "Usage service returned HTTP \(code)."
        case .badResponse: return "Unexpected response from the usage service."
        }
    }

    var isLoginProblem: Bool {
        switch self {
        case .notSignedIn, .tokenExpired, .needsTool: return true
        case .loginInUse, .noPlan, .keychainDenied, .http, .badResponse: return false
        }
    }

    /// Worth trying again within a minute, because it ends without the user doing anything in Menuki.
    var passesByItself: Bool {
        if case .loginInUse = self { return true }
        return false
    }
}

func sortedWindows(_ windows: [UsageWindow]) -> [UsageWindow] {
    windows.sorted { ($0.kind, $0.id) < ($1.kind, $1.id) }
}
