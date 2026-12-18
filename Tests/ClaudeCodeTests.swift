import Foundation
import Testing

@Suite("Claude Code usage windows")
struct ClaudeUsageWindowTests {
    @Test("Known windows get their kind and title, and sort session, week, then the rest")
    func knownWindows() throws {
        let body = json([
            "seven_day_opus": ["utilization": 92, "resets_at": "2026-12-22T03:00:00Z"],
            "seven_day": ["utilization": 61.5, "resets_at": "2026-12-22T03:00:00.123Z"],
            "five_hour": ["utilization": 24, "resets_at": "2026-12-18T15:00:00Z"],
        ])
        let windows = try parseClaudeWindows(Data(body.utf8))
        #expect(windows.map(\.id) == ["five_hour", "seven_day", "seven_day_opus"])
        #expect(windows.map(\.kind) == [.session, .weekly, .other])
        #expect(windows.map(\.title) == ["Current session", "Current week", "Current week (Opus)"])
        #expect(windows.map(\.percent) == [24, 61.5, 92])
        #expect(windows[0].resetsAt == instant("2026-12-18T15:00:00Z"))
        #expect(windows[1].resetsAt == Date(timeIntervalSince1970: instant("2026-12-22T03:00:00Z").timeIntervalSince1970 + 0.123))
    }

    @Test("A new window from the service still shows, titled from its key")
    func unknownWindow() throws {
        let windows = try parseClaudeWindows(Data(json(["seven_day_oauth_apps": ["utilization": 5, "resets_at": NSNull()]]).utf8))
        #expect(windows.count == 1)
        #expect(windows[0].title == "Seven Day Oauth Apps")
        #expect(windows[0].kind == .other)
        #expect(windows[0].resetsAt == nil)
    }

    @Test("Entries without a utilization are not windows")
    func skipsNonWindows() throws {
        let body = json(["five_hour": NSNull(), "extra_usage": ["is_enabled": false], "seven_day": ["utilization": 10]])
        #expect(try parseClaudeWindows(Data(body.utf8)).map(\.id) == ["seven_day"])
    }

    @Test("An empty object has no windows")
    func emptyObject() throws {
        #expect(try parseClaudeWindows(Data("{}".utf8)).isEmpty)
    }

    @Test("A response that isn't a JSON object is rejected")
    func badResponses() {
        #expect(errorMessage { _ = try parseClaudeWindows(Data("[1,2]".utf8)) } == "Unexpected response from the usage service.")
        #expect(errorMessage { _ = try parseClaudeWindows(Data("not json".utf8)) } != nil)
    }
}

@Suite("Claude Code transcripts")
struct ClaudeTranscriptTests {
    private static let FILE = URL(fileURLWithPath: "/tmp/transcript.jsonl")

    private func assistant(id: String = "msg_1", model: String = "claude-opus-5-5", session: String? = "s1",
                           timestamp: String? = "2026-12-18T10:00:00.000Z", usage: [String: Any]? = ["input_tokens": 10, "output_tokens": 5]) -> [String: Any] {
        var message: [String: Any] = ["id": id, "model": model, "role": "assistant", "content": []]
        if let usage { message["usage"] = usage }
        var line: [String: Any] = ["type": "assistant", "message": message]
        if let session { line["sessionId"] = session }
        if let timestamp { line["timestamp"] = timestamp }
        return line
    }

    private func parse(_ lines: [[String: Any]]) -> [ReplyRecord] {
        parseClaudeTranscript(Data(jsonLines(lines).utf8), url: Self.FILE)
    }

    @Test("A reply's fields are read from its line")
    func readsReply() throws {
        let replies = parse([assistant()])
        let reply = try #require(replies.first)
        #expect(replies.count == 1)
        #expect(reply.id == "msg_1")
        #expect(reply.sessionID == "s1")
        #expect(reply.model == "claude-opus-5-5")
        #expect(reply.timestamp == instant("2026-12-18T10:00:00Z"))
        #expect(reply.tokens.input == 10 && reply.tokens.output == 5 && reply.tokens.total == 15)
        #expect(reply.isFast == false)
    }

    @Test("Cache writes split by lifetime (regression: the 1-hour field was misread and priced as 5-minute)")
    func cacheWriteSplit() throws {
        let usage: [String: Any] = ["input_tokens": 1, "output_tokens": 2, "cache_read_input_tokens": 3,
                                    "cache_creation_input_tokens": 300,
                                    "cache_creation": ["ephemeral_5m_input_tokens": 100, "ephemeral_1h_input_tokens": 200]]
        let tokens = try #require(parse([assistant(usage: usage)]).first).tokens
        #expect(tokens.cacheWrite5m == 100)
        #expect(tokens.cacheWrite1h == 200)
        #expect(tokens.cacheRead == 3)
        #expect(tokens.total == 306)
    }

    @Test("Without a breakdown, every cache write counts as a 5-minute write")
    func cacheWriteFallback() throws {
        let tokens = try #require(parse([assistant(usage: ["cache_creation_input_tokens": 300])]).first).tokens
        #expect(tokens.cacheWrite5m == 300)
        #expect(tokens.cacheWrite1h == 0)
    }

    @Test("With only the 1-hour part given, the rest of the total is 5-minute writes")
    func cacheWritePartial() throws {
        let usage: [String: Any] = ["cache_creation_input_tokens": 300, "cache_creation": ["ephemeral_1h_input_tokens": 200]]
        let tokens = try #require(parse([assistant(usage: usage)]).first).tokens
        #expect(tokens.cacheWrite5m == 100)
        #expect(tokens.cacheWrite1h == 200)
    }

    @Test("Fast mode is read from the usage speed")
    func fastMode() throws {
        #expect(try #require(parse([assistant(usage: ["input_tokens": 1, "speed": "fast"])]).first).isFast)
        #expect(try #require(parse([assistant(usage: ["input_tokens": 1, "speed": "standard"])]).first).isFast == false)
    }

    @Test("A reply split over several lines counts once, with its first line's usage")
    func duplicateMessageIDs() throws {
        let replies = parse([assistant(usage: ["input_tokens": 10]), assistant(usage: ["input_tokens": 99]),
                             assistant(id: "msg_2", usage: ["input_tokens": 7])])
        #expect(replies.map(\.id) == ["msg_1", "msg_2"])
        #expect(replies.map(\.tokens.input) == [10, 7])
    }

    @Test("Placeholder, incomplete and non-assistant lines are skipped")
    func skipsUnusableLines() {
        let replies = parse([
            assistant(id: "synthetic", model: SYNTHETIC_MODEL),
            assistant(id: "no-usage", usage: nil),
            assistant(id: "no-session", session: nil),
            assistant(id: "no-time", timestamp: nil),
            assistant(id: "bad-time", timestamp: "yesterday"),
            ["type": "user", "sessionId": "s1", "timestamp": "2026-12-18T10:00:00Z",
             "message": ["role": "user", "content": #"{"type":"assistant"} pasted by the user"#]],
            assistant(id: "kept"),
        ])
        #expect(replies.map(\.id) == ["kept"])
    }

    @Test("A corrupt line is skipped without losing the lines around it")
    func corruptLine() {
        let text = json(assistant(id: "a")) + "\n{\"type\":\"assistant\", broken\n" + json(assistant(id: "b")) + "\n"
        #expect(parseClaudeTranscript(Data(text.utf8), url: Self.FILE).map(\.id) == ["a", "b"])
    }

    @Test("An empty file has no replies")
    func emptyFile() {
        #expect(parseClaudeTranscript(Data(), url: Self.FILE).isEmpty)
    }
}
