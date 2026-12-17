import Combine
import Foundation

let DEFAULT_REFRESH_MINUTES = 30
/// Opening the panel refetches unless the data is younger than this.
let MIN_FETCH_GAP: TimeInterval = 60
let BASE_BACKOFF: TimeInterval = 300
let MAX_BACKOFF: TimeInterval = 3600
/// `security` exits with this when the Keychain has no such item.
let SECURITY_ITEM_NOT_FOUND: Int32 = 44
let CLAUDE_USAGE_URL = URL(string: "https://api.anthropic.com/api/oauth/usage")!

// MARK: - Model

let MENU_BAR_METRIC_KEY = "menuBarMetric"

/// Which limit the menu bar shows for each account.
enum MenuBarMetric: String, CaseIterable, Identifiable {
    case weekly, session, highest

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weekly: return "Current week"
        case .session: return "Current session"
        case .highest: return "Closest to its limit"
        }
    }
}

struct UsageWindow: Identifiable {
    let id: String
    let percent: Double
    let resetsAt: Date?

    var title: String {
        switch id {
        case "five_hour": return "Current session"
        case "seven_day": return "Current week"
        case "seven_day_opus": return "Current week (Opus)"
        case "seven_day_sonnet": return "Current week (Sonnet)"
        default: return id.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    var sortRank: Int { ["five_hour", "seven_day"].firstIndex(of: id) ?? 2 }
}

/// Last good data is kept when a fetch fails, so a 429 never blanks the panel.
struct AccountState {
    var keychainService: String
    var plan: String?
    var windows: [UsageWindow] = []
    var fetchedAt: Date?
    var problem: String?
    var nextFetchAllowed: Date = .distantPast
    var rateLimitStreak = 0

    func percent(for metric: MenuBarMetric) -> Double? {
        switch metric {
        case .weekly: return windows.first { $0.id == "seven_day" }?.percent
        case .session: return windows.first { $0.id == "five_hour" }?.percent
        case .highest: return windows.map(\.percent).max()
        }
    }
}

enum FetchResult {
    case success(plan: String?, windows: [UsageWindow])
    case rateLimited(retryAfter: TimeInterval?)
    case failure(String)
}

enum UsageError: LocalizedError {
    case notSignedIn(String), keychainDenied, tokenExpired(String), http(Int), badResponse

    var errorDescription: String? {
        switch self {
        case .notSignedIn(let folder): return "No Claude Code login in \(folder)."
        case .keychainDenied: return "Keychain access was denied."
        case .tokenExpired(let folder): return "Login expired. Open Claude Code for \(folder) once."
        case .http(let code): return "Usage service returned HTTP \(code)."
        case .badResponse: return "Unexpected response from the usage service."
        }
    }
}

// MARK: - Claude Code

struct Credentials {
    let accessToken: String
    let expiresAt: Date
    let plan: String?
}

func readClaudeCredentials(for account: AccountConfig) throws -> Credentials {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
    process.arguments = ["find-generic-password", "-s", account.keychainService, "-w"]
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = FileHandle.nullDevice
    try process.run()
    let data = pipe.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    if process.terminationStatus == SECURITY_ITEM_NOT_FOUND { throw UsageError.notSignedIn(account.folderDisplayName) }
    guard process.terminationStatus == 0 else { throw UsageError.keychainDenied }
    guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let oauth = json["claudeAiOauth"] as? [String: Any],
          let token = oauth["accessToken"] as? String
    else { throw UsageError.notSignedIn(account.folderDisplayName) }
    let expiresMs = (oauth["expiresAt"] as? NSNumber)?.doubleValue ?? 0
    return Credentials(accessToken: token,
                       expiresAt: Date(timeIntervalSince1970: expiresMs / 1000),
                       plan: oauth["subscriptionType"] as? String)
}

func parseDate(_ value: Any?) -> Date? {
    guard let text = value as? String else { return nil }
    let formatter = ISO8601DateFormatter()
    formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    if let date = formatter.date(from: text) { return date }
    formatter.formatOptions = [.withInternetDateTime]
    return formatter.date(from: text)
}

/// Any top-level object carrying a `utilization` is a limit window, so new windows show up automatically.
func parseClaudeWindows(_ data: Data) throws -> [UsageWindow] {
    guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
        throw UsageError.badResponse
    }
    return json.compactMap { key, value -> UsageWindow? in
        guard let window = value as? [String: Any],
              let percent = (window["utilization"] as? NSNumber)?.doubleValue else { return nil }
        return UsageWindow(id: key, percent: percent, resetsAt: parseDate(window["resets_at"]))
    }
    .sorted { ($0.sortRank, $0.id) < ($1.sortRank, $1.id) }
}

func fetchClaudeUsage(for account: AccountConfig) async throws -> FetchResult {
    let credentials = try await Task.detached { try readClaudeCredentials(for: account) }.value
    guard credentials.expiresAt > .now else { throw UsageError.tokenExpired(account.folderDisplayName) }
    var request = URLRequest(url: CLAUDE_USAGE_URL, timeoutInterval: 15)
    request.setValue("Bearer \(credentials.accessToken)", forHTTPHeaderField: "Authorization")
    request.setValue("oauth-2025-04-20", forHTTPHeaderField: "anthropic-beta")
    let (data, response) = try await URLSession.shared.data(for: request)
    let http = response as? HTTPURLResponse
    switch http?.statusCode ?? 0 {
    case 200: return .success(plan: credentials.plan, windows: try parseClaudeWindows(data))
    case 429: return .rateLimited(retryAfter: http?.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init))
    case 401: throw UsageError.tokenExpired(account.folderDisplayName)
    case let code: throw UsageError.http(code)
    }
}

func fetchUsage(for account: AccountConfig) async -> FetchResult {
    do {
        switch account.provider {
        case .claudeCode: return try await fetchClaudeUsage(for: account)
        }
    } catch {
        return .failure(error.localizedDescription)
    }
}

// MARK: - Store

@MainActor
final class UsageStore: ObservableObject {
    @Published var states: [AccountConfig.ID: AccountState] = [:]
    @Published var isRefreshing = false
    let accounts: AccountsStore
    private var accountsObserver: AnyCancellable?

    init(accounts: AccountsStore) {
        self.accounts = accounts
        accountsObserver = accounts.$accounts
            .dropFirst()
            .debounce(for: .seconds(1), scheduler: RunLoop.main)
            .sink { [weak self] _ in Task { await self?.refresh() } }
    }

    func startAutoRefresh() {
        Task {
            while !Task.isCancelled {
                await refresh()
                let minutes = UserDefaults.standard.object(forKey: "refreshMinutes") as? Int ?? DEFAULT_REFRESH_MINUTES
                try? await Task.sleep(for: .seconds(minutes * 60))
            }
        }
    }

    func refresh() async {
        guard !isRefreshing else { return }
        if Demo.isEnabled { return await pretendRefresh() }
        dropStaleStates()
        let due = accounts.accounts.filter { isDue(states[$0.id]) }
        guard !due.isEmpty else { return }
        isRefreshing = true
        await withTaskGroup(of: (AccountConfig, FetchResult).self) { group in
            for account in due {
                group.addTask { (account, await fetchUsage(for: account)) }
            }
            for await (account, result) in group { apply(result, to: account) }
        }
        isRefreshing = false
    }

    private func pretendRefresh() async {
        isRefreshing = true
        try? await Task.sleep(for: .milliseconds(700))
        states = Demo.states(for: accounts.accounts)
        isRefreshing = false
    }

    /// Forget data for removed accounts, and for accounts now pointing at a different login.
    private func dropStaleStates() {
        let services = Dictionary(uniqueKeysWithValues: accounts.accounts.map { ($0.id, $0.keychainService) })
        states = states.filter { id, state in services[id] == state.keychainService }
    }

    private func isDue(_ state: AccountState?) -> Bool {
        guard let state else { return true }
        guard Date.now >= state.nextFetchAllowed else { return false }
        guard let fetchedAt = state.fetchedAt else { return true }
        return Date.now.timeIntervalSince(fetchedAt) >= MIN_FETCH_GAP
    }

    private func apply(_ result: FetchResult, to account: AccountConfig) {
        var state = states[account.id] ?? AccountState(keychainService: account.keychainService)
        switch result {
        case .success(let plan, let windows):
            state = AccountState(keychainService: account.keychainService, plan: plan, windows: windows, fetchedAt: .now)
        case .rateLimited(let retryAfter):
            state.rateLimitStreak += 1
            let backoff = min(BASE_BACKOFF * pow(2, Double(state.rateLimitStreak - 1)), MAX_BACKOFF)
            state.nextFetchAllowed = .now.addingTimeInterval(max(retryAfter ?? 0, backoff))
            state.problem = "Rate limited. Retrying at \(state.nextFetchAllowed.formatted(date: .omitted, time: .shortened))."
        case .failure(let message):
            state.problem = message
            state.nextFetchAllowed = .now.addingTimeInterval(MIN_FETCH_GAP)
        }
        states[account.id] = state
    }

    var lastUpdated: Date? { states.values.compactMap(\.fetchedAt).min() }

    func menuTitle(showing metric: MenuBarMetric) -> String {
        accounts.accounts.filter(\.showsInMenuBar).map { account in
            let value = states[account.id]?.percent(for: metric).map { "\(Int($0.rounded()))%" } ?? "–"
            return account.menuLabel.isEmpty ? value : "\(account.menuLabel)\u{2009}\(value)"
        }.joined(separator: " ")
    }
}
