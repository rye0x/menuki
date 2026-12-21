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

/// Counts parses across the reader's actor; the lock keeps the count exact.
private final class ParseCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func increment() { lock.lock(); value += 1; lock.unlock() }
    var count: Int { lock.lock(); defer { lock.unlock() }; return value }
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
        let reader = HistoryReader(subfolders: CLAUDE_HISTORY_SUBFOLDERS, parse: parseClaudeTranscript)
        let ids = await reader.replies(in: folder.url, since: start).map(\.id).sorted()
        #expect(ids == ["a", "b"])
    }

    @Test("A reply copied into a resumed session's file counts once")
    func copiedReplies() async throws {
        let folder = try TempFolder()
        try folder.write(line("a", "2026-03-09T10:00:00Z"), to: "projects/app/first.jsonl", modified: recent)
        try folder.write(line("a", "2026-03-09T10:00:00Z") + line("b", "2026-03-09T11:00:00Z"),
                         to: "projects/other/resumed.jsonl", modified: recent)
        let reader = HistoryReader(subfolders: CLAUDE_HISTORY_SUBFOLDERS, parse: parseClaudeTranscript)
        #expect(await reader.replies(in: folder.url, since: start).map(\.id).sorted() == ["a", "b"])
    }

    @Test("A missing folder gives no replies")
    func missingFolder() async throws {
        let folder = try TempFolder()
        let reader = HistoryReader(subfolders: ["projects"], parse: parseClaudeTranscript)
        #expect(await reader.replies(in: folder.url.appendingPathComponent("nope"), since: start).isEmpty)
    }

    @Test("An unchanged file is read once; a changed file is read again; a deleted file drops out")
    func caching() async throws {
        let folder = try TempFolder()
        let counter = ParseCounter()
        let reader = HistoryReader(subfolders: ["projects"]) { data, url in
            counter.increment()
            return parseClaudeTranscript(data, url: url)
        }
        let file = try folder.write(line("a", "2026-03-09T10:00:00Z"), to: "projects/one.jsonl", modified: recent)
        #expect(await reader.replies(in: folder.url, since: start).map(\.id) == ["a"])
        #expect(await reader.replies(in: folder.url, since: start).map(\.id) == ["a"])
        #expect(counter.count == 1)

        try folder.write(line("a2", "2026-03-09T10:30:00Z"), to: "projects/one.jsonl", modified: recent.addingTimeInterval(60))
        #expect(await reader.replies(in: folder.url, since: start).map(\.id) == ["a2"])
        #expect(counter.count == 2)

        try FileManager.default.removeItem(at: file)
        #expect(await reader.replies(in: folder.url, since: start).isEmpty)
    }
}
