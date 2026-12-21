import Foundation

let NEWLINE = UInt8(ascii: "\n")
let HISTORY_FILE_EXTENSION = "jsonl"

/// Reads model replies out of a tool's .jsonl history files, rereading a file only when it changed.
/// A reply is counted once even when several files hold it: resuming or forking a session copies
/// the earlier conversation into the new file, sometimes in another project's folder.
actor HistoryReader {
    private struct CachedFile {
        let modified: Date
        let replies: [ReplyRecord]
    }

    private let subfolders: [String]
    private let parse: @Sendable (Data, URL) -> [ReplyRecord]
    private var cache: [URL: CachedFile] = [:]

    init(subfolders: [String], parse: @escaping @Sendable (Data, URL) -> [ReplyRecord]) {
        self.subfolders = subfolders
        self.parse = parse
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
        let replies = (try? Data(contentsOf: url, options: .mappedIfSafe)).map { parse($0, url) } ?? []
        cache[url] = CachedFile(modified: modified, replies: replies)
        return replies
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
