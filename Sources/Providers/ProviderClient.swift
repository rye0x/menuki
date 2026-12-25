import Foundation

let REQUEST_TIMEOUT: TimeInterval = 15

func fetchUsage(for account: AccountConfig) async -> FetchResult {
    do {
        switch account.provider {
        case .claudeCode: return try await fetchClaudeUsage(for: account)
        case .codex: return try await fetchCodexUsage(for: account)
        case .cursor: return try await fetchCursorUsage(for: account)
        case .gemini: return try await fetchGeminiUsage()
        }
    } catch {
        return .failure(error.localizedDescription, isLoginProblem: (error as? UsageError)?.isLoginProblem ?? false,
                        passesByItself: error is URLError || (error as? UsageError)?.passesByItself == true)
    }
}

/// Maps the HTTP status of a usage request to a result, or throws for errors worth showing.
func usageResult(_ response: URLResponse, account: AccountConfig,
                 onSuccess: () throws -> FetchResult) throws -> FetchResult {
    let http = response as? HTTPURLResponse
    switch http?.statusCode ?? 0 {
    case 200: return try onSuccess()
    case 429: return .rateLimited(retryAfter: http?.value(forHTTPHeaderField: "Retry-After").flatMap(TimeInterval.init))
    case 401, 403: throw UsageError.tokenExpired(tool: account.provider.toolName, folder: account.folderDisplayName)
    case let code: throw UsageError.http(code)
    }
}
