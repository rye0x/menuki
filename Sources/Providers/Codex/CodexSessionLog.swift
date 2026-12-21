import Foundation

let CODEX_HISTORY_SUBFOLDERS = ["sessions", "archived_sessions"]
private let TOKEN_COUNT_MARKER = Data(#""token_count""#.utf8)
private let TURN_CONTEXT_MARKER = Data(#""turn_context""#.utf8)
private let SESSION_META_MARKER = Data(#""session_meta""#.utf8)
private let UNKNOWN_MODEL = "unknown"

/// The fields Menuki reads from a Codex session log line. Field names follow the Codex CLI's own models.
private struct SessionLine: Decodable {
    struct Usage: Decodable {
        let inputTokens: Int?
        let cachedInputTokens: Int?
        let outputTokens: Int?
        let totalTokens: Int?

        /// OpenAI counts cached input inside input tokens; Menuki keeps them apart.
        var breakdown: TokenBreakdown {
            let cached = cachedInputTokens ?? 0
            return TokenBreakdown(input: max((inputTokens ?? 0) - cached, 0), output: outputTokens ?? 0, cacheRead: cached)
        }
    }

    struct Info: Decodable {
        let totalTokenUsage: Usage?
        let lastTokenUsage: Usage?
    }

    struct Payload: Decodable {
        let type: String?
        let id: String?
        let model: String?
        let info: Info?
    }

    let timestamp: String?
    let type: String
    let payload: Payload?
}

/// Model replies in one Codex session log. Each `token_count` event carries the last turn's usage;
/// an event whose running total didn't grow repeats the previous one and is skipped.
struct CodexSessionParser: HistoryParser {
    private var sessionID: String
    private var model = UNKNOWN_MODEL
    private var lastTotal = -1

    init(url: URL) {
        sessionID = url.deletingPathExtension().lastPathComponent
    }

    mutating func replies(in data: Data) -> [ReplyRecord] {
        let decoder = snakeCaseDecoder()
        let lines = jsonLines(data, containing: [TOKEN_COUNT_MARKER, TURN_CONTEXT_MARKER, SESSION_META_MARKER])
            .compactMap { try? decoder.decode(SessionLine.self, from: $0) }
        var replies: [ReplyRecord] = []
        for line in lines {
            switch (line.type, line.payload?.type) {
            case ("session_meta", _): sessionID = line.payload?.id ?? sessionID
            case ("turn_context", _): model = line.payload?.model ?? model
            case ("event_msg", "token_count"):
                guard let info = line.payload?.info, let usage = info.lastTokenUsage,
                      let total = info.totalTokenUsage?.totalTokens, total > lastTotal,
                      let date = parseDate(line.timestamp) else { continue }
                lastTotal = total
                // The session's running total names the reply, so a copy of it in a resumed session's file matches.
                replies.append(ReplyRecord(id: "\(sessionID)#\(total)", sessionID: sessionID, model: model,
                                           timestamp: date, tokens: usage.breakdown))
            default: continue
            }
        }
        return replies
    }
}

func parseCodexSession(_ data: Data, url: URL) -> [ReplyRecord] {
    var parser = CodexSessionParser(url: url)
    return parser.replies(in: data)
}
