import Foundation
import Testing

private func authFile(accessToken: String?, accountID: String? = "acct_123", idToken: String? = nil) -> String {
    var tokens: [String: Any] = ["refresh_token": "r"]
    if let accessToken { tokens["access_token"] = accessToken }
    if let accountID { tokens["account_id"] = accountID }
    if let idToken { tokens["id_token"] = idToken }
    return json(["OPENAI_API_KEY": NSNull(), "tokens": tokens, "last_refresh": "2026-12-18T00:00:00Z"])
}

@Suite("Codex login file")
struct CodexAuthTests {
    @Test("Token, account, email and expiry are read from auth.json")
    func readsAuth() throws {
        let folder = try TempFolder()
        let expiry = instant("2027-01-01T00:00:00Z")
        let access = makeJWT(["exp": expiry.timeIntervalSince1970])
        try folder.write(authFile(accessToken: access, idToken: makeJWT(["email": "tester@example.com"])), to: "auth.json")
        let auth = try readCodexAuth(in: folder.url)
        #expect(auth.accessToken == access)
        #expect(auth.accountID == "acct_123")
        #expect(auth.email == "tester@example.com")
        #expect(auth.expiresAt == expiry)
    }

    @Test("Missing optional parts stay empty")
    func optionalParts() throws {
        let folder = try TempFolder()
        try folder.write(authFile(accessToken: "not-a-jwt", accountID: nil), to: "auth.json")
        let auth = try readCodexAuth(in: folder.url)
        #expect(auth.accountID == nil)
        #expect(auth.email == nil)
        #expect(auth.expiresAt == nil)
    }

    @Test("No file, a corrupt file, or no access token all mean not signed in",
          arguments: [nil, "{not json", #"{"tokens":null}"#, authFile(accessToken: nil)])
    func notSignedIn(contents: String?) throws {
        let folder = try TempFolder()
        if let contents { try folder.write(contents, to: "auth.json") }
        #expect(errorMessage { _ = try readCodexAuth(in: folder.url) } == "No Codex login in \(folder.url.path).")
    }

    @Test("An expired token that can't be renewed stops before any request is sent")
    func expiredToken() async throws {
        let folder = try TempFolder()
        try folder.write(authFile(accessToken: makeJWT(["exp": Date.now.timeIntervalSince1970 - 60])), to: "auth.json")
        let account = AccountConfig(name: "ChatGPT", menuLabel: "G", provider: .codex, configDir: folder.url.path, accent: .lavender)
        let message = await errorMessage { _ = try await fetchCodexUsage(for: account, renew: { _ in }) }
        #expect(message == "Login expired. Open Codex for \(folder.url.path) once.")
    }

    @Test("JWT claims decode with base64url characters and any padding")
    func jwtDecoding() {
        // Emails of different lengths exercise every padding remainder; "~~~" and "???" produce "-" and "_".
        for email in ["a@b.co", "ab@b.co", "abc@b.co", "~~~@b.co", "???@b.co"] {
            #expect(jwtClaims(makeJWT(["email": email]))?["email"] as? String == email)
        }
        #expect(jwtClaims("only-one-part") == nil)
        #expect(jwtClaims("a.%%%.c") == nil)
        #expect(jwtClaims("a.\(Data("[1]".utf8).base64EncodedString()).c") == nil)
    }
}

@Suite("Codex usage response")
struct CodexUsageTests {
    private func window(_ percent: Any, seconds: Any? = nil, resetAt: Any? = nil) -> [String: Any] {
        var window: [String: Any] = ["used_percent": percent, "reset_after_seconds": 60]
        if let seconds { window["limit_window_seconds"] = seconds }
        if let resetAt { window["reset_at"] = resetAt }
        return window
    }

    @Test("Primary and secondary windows map to session and week")
    func mapsWindows() throws {
        let body = json(["plan_type": "plus", "rate_limit": [
            "allowed": true, "limit_reached": false,
            "primary_window": window(37, seconds: 18_000, resetAt: 1_798_761_600),
            "secondary_window": window(64.5, seconds: 604_800, resetAt: 1_799_000_000)]])
        let usage = try parseCodexUsage(Data(body.utf8))
        #expect(usage.plan == "plus")
        #expect(usage.windows.map(\.id) == ["primary", "secondary"])
        #expect(usage.windows.map(\.kind) == [.session, .weekly])
        #expect(usage.windows.map(\.title) == ["Current session", "Current week"])
        #expect(usage.windows.map(\.percent) == [37, 64.5])
        #expect(usage.windows[0].resetsAt == Date(timeIntervalSince1970: 1_798_761_600))
    }

    @Test("Window length decides its kind, at every boundary",
          arguments: [(1, WindowKind.session, "Current session"), (86_400, .session, "Current session"),
                      (86_401, .other, "1-day window"), (604_800, .weekly, "Current week"),
                      (2_592_000, .other, "30-day window"), (0, .other, "Usage window")])
    func windowLengths(seconds: Int, kind: WindowKind, title: String) throws {
        let body = json(["rate_limit": ["primary_window": window(1, seconds: seconds)]])
        let mapped = try #require(try parseCodexUsage(Data(body.utf8)).windows.first)
        #expect(mapped.kind == kind)
        #expect(mapped.title == title)
    }

    @Test("A window without a length or reset time still shows")
    func missingLength() throws {
        let body = json(["rate_limit": ["secondary_window": window(12)]])
        let mapped = try #require(try parseCodexUsage(Data(body.utf8)).windows.first)
        #expect(mapped.title == "Usage window")
        #expect(mapped.resetsAt == nil)
    }

    @Test("No rate limit means no windows; no plan stays empty")
    func noRateLimit() throws {
        let usage = try parseCodexUsage(Data(json(["rate_limit": NSNull()]).utf8))
        #expect(usage.windows.isEmpty)
        #expect(usage.plan == nil)
    }

    @Test("A response that isn't the usage object is rejected", arguments: ["[]", "not json", #"{"rate_limit":{"primary_window":{"used_percent":"high"}}}"#])
    func badResponses(body: String) {
        #expect(errorMessage { _ = try parseCodexUsage(Data(body.utf8)) } == "Unexpected response from the usage service.")
    }
}

@Suite("Codex session logs")
struct CodexSessionTests {
    private static let FILE = URL(fileURLWithPath: "/tmp/sessions/rollout-2026-12-18-abc.jsonl")

    private func usage(_ input: Int, cached: Int, output: Int, total: Int) -> [String: Any] {
        ["input_tokens": input, "cached_input_tokens": cached, "output_tokens": output, "reasoning_output_tokens": 0, "total_tokens": total]
    }

    private func tokenCount(_ time: String, total: [String: Any], last: [String: Any]) -> [String: Any] {
        ["timestamp": time, "type": "event_msg", "payload": ["type": "token_count", "info": ["total_token_usage": total, "last_token_usage": last]]]
    }

    private func parse(_ lines: [[String: Any]]) -> [ReplyRecord] {
        parseCodexSession(Data(jsonLines(lines).utf8), url: Self.FILE)
    }

    @Test("Each turn's usage becomes a reply, with cached input kept apart")
    func readsTurns() {
        let replies = parse([
            ["timestamp": "2026-12-18T01:00:00Z", "type": "session_meta", "payload": ["id": "sess-A"]],
            ["timestamp": "2026-12-18T01:00:01Z", "type": "turn_context", "payload": ["model": "gpt-6.3-astra"]],
            tokenCount("2026-12-18T01:00:05Z", total: usage(1_000, cached: 200, output: 100, total: 1_100),
                       last: usage(1_000, cached: 200, output: 100, total: 1_100)),
            tokenCount("2026-12-18T01:05:00Z", total: usage(3_000, cached: 1_200, output: 300, total: 3_300),
                       last: usage(2_000, cached: 1_000, output: 200, total: 2_200)),
        ])
        #expect(replies.map(\.id) == ["sess-A#1100", "sess-A#3300"])
        #expect(replies.allSatisfy { $0.sessionID == "sess-A" && $0.model == "gpt-6.3-astra" })
        #expect(replies.map(\.tokens.input) == [800, 1_000])
        #expect(replies.map(\.tokens.cacheRead) == [200, 1_000])
        #expect(replies.map(\.tokens.output) == [100, 200])
        #expect(replies.reduce(0) { $0 + $1.tokens.total } == 3_300)
        #expect(replies[1].timestamp == instant("2026-12-18T01:05:00Z"))
    }

    @Test("A repeated event, an event with no usage, and a total that doesn't grow are skipped")
    func skipsRepeats() {
        let first = usage(100, cached: 0, output: 10, total: 110)
        let replies = parse([
            tokenCount("2026-12-18T01:00:00Z", total: first, last: first),
            tokenCount("2026-12-18T01:00:01Z", total: first, last: first),
            ["timestamp": "2026-12-18T01:00:02Z", "type": "event_msg", "payload": ["type": "token_count", "info": NSNull()]],
            tokenCount("2026-12-18T01:00:03Z", total: usage(50, cached: 0, output: 5, total: 55), last: first),
        ])
        #expect(replies.count == 1)
    }

    @Test("The model follows the latest turn context; before any, it is unknown")
    func modelChanges() {
        let replies = parse([
            tokenCount("2026-12-18T01:00:00Z", total: usage(10, cached: 0, output: 1, total: 11), last: usage(10, cached: 0, output: 1, total: 11)),
            ["timestamp": "2026-12-18T01:00:01Z", "type": "turn_context", "payload": ["model": "model-a"]],
            tokenCount("2026-12-18T01:00:02Z", total: usage(20, cached: 0, output: 2, total: 22), last: usage(10, cached: 0, output: 1, total: 11)),
            ["timestamp": "2026-12-18T01:00:03Z", "type": "turn_context", "payload": ["model": "model-b"]],
            tokenCount("2026-12-18T01:00:04Z", total: usage(30, cached: 0, output: 3, total: 33), last: usage(10, cached: 0, output: 1, total: 11)),
        ])
        #expect(replies.map(\.model) == ["unknown", "model-a", "model-b"])
    }

    @Test("Without a session_meta line, the file name is the session")
    func sessionFromFileName() {
        let replies = parse([tokenCount("2026-12-18T01:00:00Z", total: usage(1, cached: 0, output: 1, total: 2), last: usage(1, cached: 0, output: 1, total: 2))])
        #expect(replies.first?.sessionID == "rollout-2026-12-18-abc")
    }

    @Test("More cached than input never makes input negative")
    func cachedAboveInput() {
        let odd = usage(10, cached: 50, output: 1, total: 11)
        #expect(parse([tokenCount("2026-12-18T01:00:00Z", total: odd, last: odd)]).first?.tokens.input == 0)
    }

    @Test("Corrupt lines and events without a valid time are skipped")
    func corruptLines() {
        let good = usage(5, cached: 0, output: 5, total: 10)
        let text = "{\"type\":\"event_msg\" broken token_count\n"
            + json(tokenCount("not a date", total: good, last: good)) + "\n"
            + json(tokenCount("2026-12-18T01:00:00Z", total: good, last: good)) + "\n"
        #expect(parseCodexSession(Data(text.utf8), url: Self.FILE).count == 1)
    }
}
