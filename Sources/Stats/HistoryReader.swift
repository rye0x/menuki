import Foundation

let NEWLINE = UInt8(ascii: "\n")
let HISTORY_FILE_EXTENSION = "jsonl"
/// How much of the end of what was read is kept, to notice a file that was rewritten rather than appended to.
let REREAD_CHECK_BYTES = 256

/// Reads one history file in order, a run of complete lines at a time, remembering what earlier lines
/// said (a session's ID and model, its running total, the replies already seen).
protocol HistoryParser: Sendable {
    mutating func replies(in lines: Data) -> [ReplyRecord]
}

/// Reads model replies out of a tool's .jsonl history files. A file that grew is read only from where
/// the last read stopped, since the tools append to them; one that was rewritten is read again.
/// A reply is counted once even when several files hold it: resuming or forking a session copies
/// the earlier conversation into the new file, sometimes in another project's folder.
actor HistoryReader {
    private struct ReadFile {
        var parser: any HistoryParser
        var modified: Date
        /// Bytes read so far, always just past a newline, so a line being written is left for next time.
        var readTo = 0
        var endOfRead = Data()
        var replies: [ReplyRecord] = []

        /// Whether `data` is the file as last read with lines added at the end.
        func isAppended(_ data: Data) -> Bool {
            data.count >= readTo && data[(readTo - endOfRead.count)..<readTo] == endOfRead
        }

        mutating func readNewLines(of data: Data) {
            guard let lastNewline = data[readTo...].lastIndex(of: NEWLINE) else { return }
            let end = lastNewline + 1
            replies += parser.replies(in: data[readTo..<end])
            readTo = end
            // A copy, so the cache doesn't keep the whole mapped file alive.
            endOfRead = data.subdata(in: max(0, end - REREAD_CHECK_BYTES)..<end)
        }
    }

    private let subfolders: [String]
    private let makeParser: @Sendable (URL) -> any HistoryParser
    private var cache: [URL: ReadFile] = [:]

    init(subfolders: [String], parser makeParser: @escaping @Sendable (URL) -> any HistoryParser) {
        self.subfolders = subfolders
        self.makeParser = makeParser
    }

    func replies(in configFolder: URL, since start: Date) -> [ReplyRecord] {
        let files = subfolders.reduce(into: [URL: Date]()) { files, name in
            files.merge(historyFiles(in: configFolder.appendingPathComponent(name), modifiedSince: start)) { a, _ in a }
        }
        cache = cache.filter { files.keys.contains($0.key) }
        var seen = Set<String>()
        return files.flatMap { url, modified in cachedReplies(url: url, modified: modified) }
            .filter { $0.timestamp >= start && seen.insert($0.id).inserted }
    }

    private func cachedReplies(url: URL, modified: Date) -> [ReplyRecord] {
        if let cached = cache[url], cached.modified == modified { return cached.replies }
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else {
            cache[url] = nil
            return []
        }
        var file = cache[url].flatMap { $0.isAppended(data) ? $0 : nil } ?? ReadFile(parser: makeParser(url), modified: modified)
        file.modified = modified
        file.readNewLines(of: data)
        cache[url] = file
        return file.replies
    }

    private func historyFiles(in folder: URL, modifiedSince start: Date) -> [URL: Date] {
        let keys: [URLResourceKey] = [.contentModificationDateKey]
        guard let walker = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: keys) else { return [:] }
        var files: [URL: Date] = [:]
        for case let url as URL in walker where url.pathExtension == HISTORY_FILE_EXTENSION {
            guard let modified = try? url.resourceValues(forKeys: Set(keys)).contentModificationDate,
                  modified >= start else { continue }
            files[url] = modified
        }
        return files
    }
}

/// Splits a .jsonl file into lines, keeping only those that contain one of `markers`, before any JSON parsing.
func jsonLines(_ data: Data, containing markers: [Data]) -> [Data] {
    data.split(separator: NEWLINE)
        .filter { line in markers.contains { line.range(of: $0) != nil } }
        .map { Data($0) }
}

func snakeCaseDecoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return decoder
}
