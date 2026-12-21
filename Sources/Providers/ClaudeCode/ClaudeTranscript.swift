import Foundation

/// Claude Code writes these placeholders for messages it made up itself, not ones a model sent.
let SYNTHETIC_MODEL = "<synthetic>"
let CLAUDE_HISTORY_SUBFOLDERS = ["projects"]
private let ASSISTANT_MARKER = Data(#""type":"assistant""#.utf8)
private let FAST_SPEED = "fast"

/// The fields Menuki reads from a Claude Code transcript line. Everything else, including the conversation, is ignored.
private struct TranscriptLine: Decodable {
    /// Snake-case conversion turns "ephemeral_1h_input_tokens" into "ephemeral1HInputTokens" (capital H),
    /// so the keys are spelled that way here; the lowercase spelling would never match.
    struct CacheCreation: Decodable {
        let ephemeral5mInputTokens: Int?
        let ephemeral1hInputTokens: Int?

        enum CodingKeys: String, CodingKey {
            case ephemeral5mInputTokens = "ephemeral5MInputTokens"
            case ephemeral1hInputTokens = "ephemeral1HInputTokens"
        }
    }

    struct Usage: Decodable {
        let inputTokens: Int?
        let outputTokens: Int?
        let cacheCreationInputTokens: Int?
        let cacheReadInputTokens: Int?
        let cacheCreation: CacheCreation?
        let speed: String?

        /// Cache writes split by lifetime when the transcript says so; otherwise all count as 5-minute writes.
        var breakdown: TokenBreakdown {
            let oneHour = cacheCreation?.ephemeral1hInputTokens ?? 0
            let fiveMinutes = cacheCreation?.ephemeral5mInputTokens ?? ((cacheCreationInputTokens ?? 0) - oneHour)
            return TokenBreakdown(input: inputTokens ?? 0, output: outputTokens ?? 0,
                                  cacheWrite5m: fiveMinutes, cacheWrite1h: oneHour,
                                  cacheRead: cacheReadInputTokens ?? 0)
        }
    }

    struct Message: Decodable {
        let id: String?
        let model: String?
        let usage: Usage?
    }

    let type: String
    let timestamp: String?
    let sessionId: String?
    let message: Message?

    var reply: ReplyRecord? {
        guard type == "assistant", let message, let id = message.id, let model = message.model,
              model != SYNTHETIC_MODEL, let usage = message.usage,
              let sessionId, let date = parseDate(timestamp) else { return nil }
        return ReplyRecord(id: id, sessionID: sessionId, model: model, timestamp: date,
                           tokens: usage.breakdown, isFast: usage.speed == FAST_SPEED)
    }
}

/// Model replies in one Claude Code transcript. A reply spans several lines that repeat its usage,
/// so each message ID is kept once, with its first line's usage.
struct ClaudeTranscriptParser: HistoryParser {
    private var seen = Set<String>()

    mutating func replies(in data: Data) -> [ReplyRecord] {
        let decoder = snakeCaseDecoder()
        return jsonLines(data, containing: [ASSISTANT_MARKER])
            .compactMap { try? decoder.decode(TranscriptLine.self, from: $0).reply }
            .filter { seen.insert($0.id).inserted }
    }
}

func parseClaudeTranscript(_ data: Data, url: URL) -> [ReplyRecord] {
    var parser = ClaudeTranscriptParser()
    return parser.replies(in: data)
}
