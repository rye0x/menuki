import Foundation
import Testing

/// scripts/test.sh runs with TZ=America/New_York, where clocks went forward on March 8, 2026.
private let NOW = instant("2026-03-10T12:00:00-04:00")

private func reply(_ time: String, model: String = "claude-opus-5-5", session: String = "s1",
                   tokens: TokenBreakdown = TokenBreakdown(input: 100)) -> ReplyRecord {
    ReplyRecord(id: UUID().uuidString, sessionID: session, model: model, timestamp: instant(time), tokens: tokens)
}

@Suite("Recent days")
struct RecentDaysTests {
    @Test("Seven local midnights, oldest first, ending today, across a daylight saving change")
    func sevenDays() {
        let days = recentDays(until: NOW)
        let calendar = Calendar.current
        #expect(calendar.timeZone.identifier == "America/New_York")
        #expect(days.count == STATS_DAYS)
        #expect(days.map { calendar.component(.day, from: $0) } == [4, 5, 6, 7, 8, 9, 10])
        #expect(days.allSatisfy { calendar.component(.hour, from: $0) == 0 && calendar.component(.minute, from: $0) == 0 })
        #expect(days.first == instant("2026-03-04T00:00:00-05:00"))
        #expect(days.last == instant("2026-03-10T00:00:00-04:00"))
        // March 8 is 23 hours long.
        #expect(days[5].timeIntervalSince(days[4]) == 23 * 3600)
    }

    @Test("Just after midnight, today is the new day")
    func justAfterMidnight() {
        #expect(recentDays(until: instant("2026-03-10T00:00:01-04:00")).last == instant("2026-03-10T00:00:00-04:00"))
        #expect(recentDays(until: instant("2026-03-09T23:59:59-04:00")).last == instant("2026-03-09T00:00:00-04:00"))
    }
}

@Suite("Weekly summary")
struct SummaryTests {
    private let days = recentDays(until: NOW)

    @Test("Replies land on their local day, including both sides of the clock change")
    func bucketsByLocalDay() {
        let stats = summarize([
            reply("2026-03-08T01:30:00-05:00"),
            reply("2026-03-08T23:30:00-04:00"),
            reply("2026-03-09T00:00:00-04:00"),
            reply("2026-03-04T00:00:00-05:00"),
        ], days: days)
        #expect(stats.days.map(\.tokens) == [100, 0, 0, 0, 200, 100, 0])
        #expect(stats.totalTokens == 400)
        #expect(stats.activeDays == 3)
    }

    @Test("Replies outside the week are left out of every total, so the chart and models agree")
    func outsideTheWeek() {
        let stats = summarize([
            reply("2026-03-03T23:59:59-05:00", model: "claude-sonnet-5-5"),
            reply("2026-03-11T00:00:00-04:00", model: "claude-sonnet-5-5"),
            reply("2026-03-05T12:00:00-05:00"),
        ], days: days)
        #expect(stats.totalTokens == 100)
        #expect(stats.replyCount == 1)
        #expect(stats.models.map(\.model) == ["claude-opus-5-5"])
        #expect(stats.models.reduce(0) { $0 + $1.tokens } == stats.totalTokens)
    }

    @Test("Models are ordered by tokens, ties by name, and sessions are counted once")
    func modelsAndSessions() {
        let stats = summarize([
            reply("2026-03-05T12:00:00-05:00", model: "claude-sonnet-5-5", session: "a"),
            reply("2026-03-05T13:00:00-05:00", model: "claude-haiku-5-5", session: "a"),
            reply("2026-03-06T12:00:00-05:00", model: "claude-opus-5-5", session: "b",
                  tokens: TokenBreakdown(input: 300)),
        ], days: days)
        #expect(stats.models.map(\.model) == ["claude-opus-5-5", "claude-haiku-5-5", "claude-sonnet-5-5"])
        #expect(stats.favoriteModel == "claude-opus-5-5")
        #expect(stats.sessionCount == 2)
        #expect(stats.replyCount == 3)
    }

    @Test("Cost adds priced models and keeps unpriced tokens apart")
    func costs() throws {
        let stats = summarize([
            reply("2026-03-05T12:00:00-05:00", model: "claude-opus-5-5", tokens: TokenBreakdown(input: 1_000_000)),
            reply("2026-03-05T13:00:00-05:00", model: "gpt-6.3-astra", tokens: TokenBreakdown(input: 500)),
        ], days: days)
        #expect(isClose(stats.estimatedCost, 4))
        #expect(stats.unpricedTokens == 500)
        #expect(stats.hasCost)
        #expect(try #require(stats.models.first { $0.model == "gpt-6.3-astra" }).cost == nil)
    }

    @Test("A model with any unpriced reply has no cost rather than a partial one")
    func partialPricing() throws {
        let stats = summarize([reply("2026-03-05T12:00:00-05:00", model: "gpt-x"), reply("2026-03-06T12:00:00-05:00", model: "gpt-x")],
                              days: days)
        #expect(stats.estimatedCost == 0)
        #expect(stats.hasCost == false)
    }

    @Test("No replies gives an empty week")
    func empty() {
        let stats = summarize([], days: days)
        #expect(stats.days.count == STATS_DAYS)
        #expect(stats.totalTokens == 0)
        #expect(stats.replyCount == 0)
        #expect(stats.favoriteModel == nil)
        #expect(stats.hasCost == false)
        #expect(stats.activeDays == 0)
    }
}

/// The text of each run of lines the reader handed to a parser; the lock keeps it exact across the reader's actor.
private final class ReadLog: @unchecked Sendable {
    private let lock = NSLock()
    private var texts: [String] = []
    func append(_ lines: Data) { lock.lock(); texts.append(String(decoding: lines, as: UTF8.self)); lock.unlock() }
    var reads: [String] { lock.lock(); defer { lock.unlock() }; return texts }
}

/// The Claude Code parser, noting what it was given.
private struct RecordingParser: HistoryParser {
    let log: ReadLog
    var parser = ClaudeTranscriptParser()

    mutating func replies(in lines: Data) -> [ReplyRecord] {
        log.append(lines)
        return parser.replies(in: lines)
    }
}

@Suite("History reader")
struct HistoryReaderTests {
    private let start = instant("2026-03-04T00:00:00-05:00")
    private let recent = instant("2026-03-09T12:00:00-04:00")

    private func line(_ id: String, _ time: String) -> String {
        jsonLines([["type": "assistant", "sessionId": "s", "timestamp": time,
                    "message": ["id": id, "model": "claude-opus-5-5", "usage": ["input_tokens": 1]]]])
    }

    @Test("Reads .jsonl files under the subfolders, skipping other files, old files and old replies")
    func readsRecentFiles() async throws {
        let folder = try TempFolder()
        try folder.write(line("a", "2026-03-09T10:00:00Z"), to: "projects/one.jsonl", modified: recent)
        try folder.write(line("b", "2026-03-09T11:00:00Z"), to: "projects/deep/sub/two.jsonl", modified: recent)
        try folder.write(line("c", "2026-03-09T11:00:00Z"), to: "projects/notes.txt", modified: recent)
        try folder.write(line("d", "2026-03-09T11:00:00Z"), to: "other/three.jsonl", modified: recent)
        try folder.write(line("e", "2026-03-01T11:00:00Z"), to: "projects/stale.jsonl", modified: instant("2026-03-01T12:00:00Z"))
        try folder.write(line("f", "2026-03-01T11:00:00Z"), to: "projects/touched.jsonl", modified: recent)
        let reader = HistoryReader(subfolders: CLAUDE_HISTORY_SUBFOLDERS) { _ in ClaudeTranscriptParser() }
        let ids = await reader.replies(in: folder.url, since: start).map(\.id).sorted()
        #expect(ids == ["a", "b"])
    }

    @Test("A reply copied into a resumed session's file counts once")
    func copiedReplies() async throws {
        let folder = try TempFolder()
        try folder.write(line("a", "2026-03-09T10:00:00Z"), to: "projects/app/first.jsonl", modified: recent)
        try folder.write(line("a", "2026-03-09T10:00:00Z") + line("b", "2026-03-09T11:00:00Z"),
                         to: "projects/other/resumed.jsonl", modified: recent)
        let reader = HistoryReader(subfolders: CLAUDE_HISTORY_SUBFOLDERS) { _ in ClaudeTranscriptParser() }
        #expect(await reader.replies(in: folder.url, since: start).map(\.id).sorted() == ["a", "b"])
    }

    @Test("A missing folder gives no replies")
    func missingFolder() async throws {
        let folder = try TempFolder()
        let reader = HistoryReader(subfolders: ["projects"]) { _ in ClaudeTranscriptParser() }
        #expect(await reader.replies(in: folder.url.appendingPathComponent("nope"), since: start).isEmpty)
    }

    @Test("An unchanged file isn't read again; a rewritten file is read from the start; a deleted file drops out")
    func caching() async throws {
        let folder = try TempFolder()
        let log = ReadLog()
        let reader = HistoryReader(subfolders: ["projects"]) { _ in RecordingParser(log: log) }
        let file = try folder.write(line("a", "2026-03-09T10:00:00Z"), to: "projects/one.jsonl", modified: recent)
        #expect(await reader.replies(in: folder.url, since: start).map(\.id) == ["a"])
        #expect(await reader.replies(in: folder.url, since: start).map(\.id) == ["a"])
        #expect(log.reads.count == 1)

        let rewritten = line("a2", "2026-03-09T10:30:00Z")
        try folder.write(rewritten, to: "projects/one.jsonl", modified: recent.addingTimeInterval(60))
        #expect(await reader.replies(in: folder.url, since: start).map(\.id) == ["a2"])
        #expect(log.reads.last == rewritten)

        try FileManager.default.removeItem(at: file)
        #expect(await reader.replies(in: folder.url, since: start).isEmpty)
    }

    @Test("Accounts sharing a reader keep each other's files, so neither is read again", arguments: [false, true])
    func twoAccounts(atOnce: Bool) async throws {
        let personal = try TempFolder(), work = try TempFolder()
        let log = ReadLog()
        let reader = HistoryReader(subfolders: ["projects"]) { _ in RecordingParser(log: log) }
        try personal.write(line("a", "2026-03-09T10:00:00Z"), to: "projects/one.jsonl", modified: recent)
        try work.write(line("b", "2026-03-09T11:00:00Z"), to: "projects/two.jsonl", modified: recent)
        for _ in 1...3 {
            if atOnce {
                async let first = reader.replies(in: personal.url, since: start)
                async let second = reader.replies(in: work.url, since: start)
                #expect(await first.map(\.id) == ["a"])
                #expect(await second.map(\.id) == ["b"])
            } else {
                #expect(await reader.replies(in: personal.url, since: start).map(\.id) == ["a"])
                #expect(await reader.replies(in: work.url, since: start).map(\.id) == ["b"])
            }
        }
        #expect(log.reads.count == 2)
    }

    @Test("Every file is read when there are more than are read at once")
    func manyFiles() async throws {
        let folder = try TempFolder()
        let ids = (0..<25).map { "reply-\($0)" }
        for id in ids { try folder.write(line(id, "2026-03-09T10:00:00Z"), to: "projects/\(id).jsonl", modified: recent) }
        let reader = HistoryReader(subfolders: ["projects"]) { _ in ClaudeTranscriptParser() }
        #expect(await Set(reader.replies(in: folder.url, since: start).map(\.id)) == Set(ids))
    }

    @Test("A file rewritten shorter than what was read is read from the start")
    func rewrittenShorter() async throws {
        let folder = try TempFolder()
        let reader = HistoryReader(subfolders: ["projects"]) { _ in ClaudeTranscriptParser() }
        try folder.write(line("a", "2026-03-09T10:00:00Z") + line("b", "2026-03-09T11:00:00Z"), to: "projects/one.jsonl", modified: recent)
        _ = await reader.replies(in: folder.url, since: start)
        try folder.write(line("c", "2026-03-09T12:00:00Z"), to: "projects/one.jsonl", modified: recent.addingTimeInterval(60))
        #expect(await reader.replies(in: folder.url, since: start).map(\.id) == ["c"])
    }

    @Test("A file that grew is read only from where the last read stopped")
    func appended() async throws {
        let folder = try TempFolder()
        let log = ReadLog()
        let reader = HistoryReader(subfolders: ["projects"]) { _ in RecordingParser(log: log) }
        let first = line("a", "2026-03-09T10:00:00Z")
        let added = line("b", "2026-03-09T11:00:00Z")
        try folder.write(first, to: "projects/one.jsonl", modified: recent)
        _ = await reader.replies(in: folder.url, since: start)
        try folder.write(first + added, to: "projects/one.jsonl", modified: recent.addingTimeInterval(60))
        #expect(await reader.replies(in: folder.url, since: start).map(\.id) == ["a", "b"])
        #expect(log.reads == [first, added])
    }

    @Test("A line still being written is read once it's finished")
    func halfWrittenLine() async throws {
        let folder = try TempFolder()
        let log = ReadLog()
        let reader = HistoryReader(subfolders: ["projects"]) { _ in RecordingParser(log: log) }
        let first = line("a", "2026-03-09T10:00:00Z")
        let second = line("b", "2026-03-09T11:00:00Z")
        let half = String(second.prefix(second.count / 2))
        try folder.write(first + half, to: "projects/one.jsonl", modified: recent)
        #expect(await reader.replies(in: folder.url, since: start).map(\.id) == ["a"])
        try folder.write(first + second, to: "projects/one.jsonl", modified: recent.addingTimeInterval(60))
        #expect(await reader.replies(in: folder.url, since: start).map(\.id) == ["a", "b"])
        #expect(log.reads == [first, second])
    }

    @Test("A reply split over lines that arrive in separate reads counts once, with its first line's usage")
    func replySplitAcrossReads() async throws {
        let folder = try TempFolder()
        let reader = HistoryReader(subfolders: ["projects"]) { _ in ClaudeTranscriptParser() }
        func usageLine(_ input: Int) -> String {
            jsonLines([["type": "assistant", "sessionId": "s", "timestamp": "2026-03-09T10:00:00Z",
                        "message": ["id": "a", "model": "claude-opus-5-5", "usage": ["input_tokens": input]]]])
        }
        try folder.write(usageLine(10), to: "projects/one.jsonl", modified: recent)
        _ = await reader.replies(in: folder.url, since: start)
        try folder.write(usageLine(10) + usageLine(99), to: "projects/one.jsonl", modified: recent.addingTimeInterval(60))
        #expect(await reader.replies(in: folder.url, since: start).map(\.tokens.input) == [10])
    }

    @Test("A Codex session keeps its ID and model for turns added later")
    func codexStateAcrossReads() async throws {
        let folder = try TempFolder()
        let reader = HistoryReader(subfolders: CODEX_HISTORY_SUBFOLDERS) { CodexSessionParser(url: $0) }
        let opening = jsonLines([
            ["timestamp": "2026-03-09T10:00:00Z", "type": "session_meta", "payload": ["id": "sess-A"]],
            ["timestamp": "2026-03-09T10:00:01Z", "type": "turn_context", "payload": ["model": "gpt-6.3-astra"]],
        ])
        let usage: [String: Any] = ["input_tokens": 100, "cached_input_tokens": 0, "output_tokens": 10, "total_tokens": 110]
        let turn = jsonLines([["timestamp": "2026-03-09T10:01:00Z", "type": "event_msg",
                               "payload": ["type": "token_count", "info": ["total_token_usage": usage, "last_token_usage": usage]]]])
        try folder.write(opening, to: "sessions/rollout.jsonl", modified: recent)
        #expect(await reader.replies(in: folder.url, since: start).isEmpty)
        try folder.write(opening + turn, to: "sessions/rollout.jsonl", modified: recent.addingTimeInterval(60))
        let replies = await reader.replies(in: folder.url, since: start)
        #expect(replies.map(\.id) == ["sess-A#110"])
        #expect(replies.map(\.model) == ["gpt-6.3-astra"])
    }
}

@Suite("Finding history lines")
struct JSONLinesTests {
    private func found(_ text: String, _ markers: [String]) -> [String] {
        jsonLines(Data(text.utf8), containing: markers.map { Data($0.utf8) }).map { String(decoding: $0, as: UTF8.self) }
    }

    @Test("Lines with a marker come back whole, once and in order", arguments: [
        ("xA\nb\nAx\n", ["A"], ["xA", "Ax"]),
        ("A\nB\nc\nBA\nA", ["A", "B"], ["A", "B", "BA", "A"]),
        ("AAA\n\n\nA\n", ["A"], ["AAA", "A"]),
        ("none\nhere\n", ["A"], []),
        ("", ["A"], []),
        ("A", ["A"], ["A"]),
        ("lo\nng\nlong\n", ["long"], ["long"]),
    ])
    func findsLines(text: String, markers: [String], lines: [String]) {
        #expect(found(text, markers) == lines)
    }

    @Test("Part of a larger file is searched on its own")
    func slice() {
        let data = Data("A1\nA2\nA3\n".utf8)
        #expect(jsonLines(data[3..<6], containing: [Data("A".utf8)]).map { String(decoding: $0, as: UTF8.self) } == ["A2"])
    }

    @Test("It agrees with splitting every line, on text made of the parts that could confuse it")
    func agreesWithSplitting() {
        let parts = ["A", "B", "AB", "x", "\n", "\n\n", "é", "{}"]
        var state: UInt64 = 7
        for _ in 0..<500 {
            let text = (0..<40).map { _ in state = state &* 6_364_136_223_846_793_005 &+ 1; return parts[Int(state >> 33) % parts.count] }.joined()
            let expected = text.split(separator: "\n").map(String.init).filter { $0.contains("AB") || $0.contains("x") }
            #expect(found(text, ["AB", "x"]) == expected)
        }
    }
}
