import Foundation
import Testing

@Suite("Formatting")
struct FormattingTests {
    @Test("Model IDs read as names", arguments: [
        ("claude-opus-4-5-20251101", "Opus 4.5"), ("claude-sonnet-5-5", "Sonnet 5.5"), ("claude-fable-5", "Fable 5"),
        ("claude-haiku-4-5-20251001", "Haiku 4.5"), ("gpt-6.3-astra", "GPT-6.3-astra"), ("unknown", "unknown"),
    ])
    func modelNames(id: String, name: String) {
        #expect(modelDisplayName(id) == name)
    }

    @Test("The panel drops \"Current\" from limit names and moves the model after a dot", arguments: [
        ("Current session", "Session"), ("Current week", "Week"),
        ("Current week (Opus)", "Week · Opus"), ("Current week (Sonnet)", "Week · Sonnet"),
        ("1-day window", "1-day window"), ("Monthly (Pro)", "Monthly · Pro"), ("(odd)", "(odd)"), ("", ""),
    ])
    func panelLimitTitles(title: String, short: String) {
        #expect(panelLimitTitle(title) == short)
    }

    @Test("Percentages round to whole numbers; no data shows a dash")
    func percentages() {
        #expect(percentText(nil) == "–")
        #expect(percentText(0) == "0%")
        #expect(percentText(49.4) == "49%")
        #expect(percentText(49.5) == "50%")
        #expect(percentText(100) == "100%")
    }

    @Test("Reset times: now, under a minute, minutes, hours, days")
    func resetTimes() {
        let now = Date.now
        #expect(shortResetText(nil) == nil)
        #expect(shortResetText(now.addingTimeInterval(-10)) == "now")
        #expect(shortResetText(now.addingTimeInterval(30)) == "<1m")
        #expect(shortResetText(now.addingTimeInterval(9 * 60 + 30)) == "9m")
        #expect(shortResetText(now.addingTimeInterval(2 * 3600 + 14 * 60 + 30)) == "2h 14m")
        // The date's exact text depends on the Mac's language; a date a week or more away needs its day number.
        let twoWeeks = now.addingTimeInterval(14 * 86_400 + 60)
        #expect(shortResetText(twoWeeks) == twoWeeks.formatted(.dateTime.month(.abbreviated).day()))
        #expect(compactResetText(now.addingTimeInterval(3 * 86_400 + 3600)) == "3d")
        #expect(compactResetText(now.addingTimeInterval(2 * 3600 + 14 * 60 + 30)) == "2h 14m")
        #expect(compactResetText(now.addingTimeInterval(-10)) == "now")
    }

    @Test("Dollars show cents below $100 and whole dollars from $100")
    func dollars() {
        #expect(usdText(0, locale: US_ENGLISH) == "$0.00")
        #expect(usdText(0.92, locale: US_ENGLISH) == "$0.92")
        #expect(usdText(48.1, locale: US_ENGLISH) == "$48.10")
        #expect(usdText(100, locale: US_ENGLISH) == "$100")
        #expect(usdText(212.4, locale: US_ENGLISH) == "$212")
        #expect(usdText(1_234.5, locale: US_ENGLISH) == "$1,234")
    }

    @Test("Token counts are short")
    func tokens() {
        #expect(compactTokens(0, locale: US_ENGLISH) == "0")
        #expect(compactTokens(999, locale: US_ENGLISH) == "999")
        #expect(compactTokens(1_200, locale: US_ENGLISH) == "1.2K")
        #expect(compactTokens(621_500_000, locale: US_ENGLISH) == "621.5M")
        #expect(compactTokens(1_260_000_000, locale: US_ENGLISH) == "1.3B")
    }

    @Test("Dates parse with and without fractional seconds; anything else is nil")
    func dates() {
        #expect(parseDate("2026-12-18T10:00:00Z") == instant("2026-12-18T10:00:00Z"))
        #expect(parseDate("2026-12-18T10:00:00.500Z") == instant("2026-12-18T10:00:00Z").addingTimeInterval(0.5))
        #expect(parseDate("2026-12-18") == nil)
        #expect(parseDate("") == nil)
        #expect(parseDate(nil) == nil)
        #expect(parseDate(12345) == nil)
    }
}

@Suite("Usage requests")
struct UsageResultTests {
    private let account = AccountConfig(name: "Work", menuLabel: "W", configDir: "/tmp/claude-work", accent: .sage)

    private func response(_ status: Int, headers: [String: String] = [:]) -> URLResponse {
        HTTPURLResponse(url: CLAUDE_USAGE_URL, statusCode: status, httpVersion: nil, headerFields: headers)!
    }

    @Test("200 runs the success handler")
    func success() throws {
        let result = try usageResult(response(200), account: account) { .success(plan: "max", windows: []) }
        guard case .success(let plan, let windows, _) = result else { Issue.record("Expected success, got \(result)"); return }
        #expect(plan == "max")
        #expect(windows.isEmpty)
    }

    @Test("429 is rate limited, with Retry-After when given")
    func rateLimited() throws {
        guard case .rateLimited(let after) = try usageResult(response(429, headers: ["Retry-After": "120"]), account: account, onSuccess: { .failure("x") })
        else { Issue.record("Expected rate limited"); return }
        #expect(after == 120)
        guard case .rateLimited(let none) = try usageResult(response(429, headers: ["Retry-After": "soon"]), account: account, onSuccess: { .failure("x") })
        else { Issue.record("Expected rate limited"); return }
        #expect(none == nil)
    }

    @Test("401 and 403 mean the login expired", arguments: [401, 403])
    func expired(status: Int) {
        #expect(errorMessage { _ = try usageResult(response(status), account: account) { .failure("x") } }
                == "Login expired. Open Claude Code for /tmp/claude-work once.")
    }

    @Test("Other statuses show the code", arguments: [404, 500, 503])
    func otherStatuses(status: Int) {
        #expect(errorMessage { _ = try usageResult(response(status), account: account) { .failure("x") } }
                == "Usage service returned HTTP \(status).")
    }

    @Test("A response that isn't HTTP is an error, not a success")
    func notHTTP() {
        let plain = URLResponse(url: CLAUDE_USAGE_URL, mimeType: nil, expectedContentLength: 0, textEncodingName: nil)
        #expect(errorMessage { _ = try usageResult(plain, account: account) { .failure("x") } } == "Usage service returned HTTP 0.")
    }

    @Test("Error messages name the tool and folder")
    func messages() {
        #expect(UsageError.notSignedIn(tool: "Codex", folder: "~/.codex").errorDescription == "No Codex login in ~/.codex.")
        #expect(UsageError.keychainDenied.errorDescription == "Keychain access was denied.")
    }
}
