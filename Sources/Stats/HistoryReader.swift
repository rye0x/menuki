import Foundation

let NEWLINE = UInt8(ascii: "\n")
let HISTORY_FILE_EXTENSION = "jsonl"
/// How much of the end of what was read is kept, to notice a file that was rewritten rather than appended to.
let REREAD_CHECK_BYTES = 256
/// Files read at once: enough to use the fast disk, without taking every core from the user's work.
let MAX_PARALLEL_READS = 4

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
    private struct ReadFile: Sendable {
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
    /// Kept per config folder: accounts share a reader, and one account's read must not forget another's files.
    private var cache: [URL: [URL: ReadFile]] = [:]

    init(subfolders: [String], parser makeParser: @escaping @Sendable (URL) -> any HistoryParser) {
        self.subfolders = subfolders
        self.makeParser = makeParser
    }

    func replies(in configFolder: URL, since start: Date) async -> [ReplyRecord] {
        let files = subfolders.reduce(into: [URL: Date]()) { files, name in
            files.merge(historyFiles(in: configFolder.appendingPathComponent(name), modifiedSince: start)) { a, _ in a }
        }
        let known = (cache[configFolder] ?? [:]).filter { files.keys.contains($0.key) }
        let read = await readChanged(files, known: known)
        cache[configFolder] = read
        var seen = Set<String>()
        return read.values.flatMap(\.replies).filter { $0.timestamp >= start && seen.insert($0.id).inserted }
    }

    /// The files as they are now: unchanged ones as known, the rest read a few at a time.
    private func readChanged(_ files: [URL: Date], known: [URL: ReadFile]) async -> [URL: ReadFile] {
        var result = known
        var changed = files.filter { known[$0.key]?.modified != $0.value }.makeIterator()
        let makeParser = makeParser
        await withTaskGroup(of: (URL, ReadFile?).self) { group in
            func readNext() {
                guard let (url, modified) = changed.next() else { return }
                group.addTask { (url, Self.read(url, modified: modified, known: known[url], makeParser: makeParser)) }
            }
            for _ in 0..<MAX_PARALLEL_READS { readNext() }
            for await (url, file) in group {
                result[url] = file
                readNext()
            }
        }
        return result
    }

    /// Nil when the file can't be read, so it's tried again next time.
    private static func read(_ url: URL, modified: Date, known: ReadFile?,
                             makeParser: @Sendable (URL) -> any HistoryParser) -> ReadFile? {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        var file = known.flatMap { $0.isAppended(data) ? $0 : nil } ?? ReadFile(parser: makeParser(url), modified: modified)
        file.modified = modified
        file.readNewLines(of: data)
        return file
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

/// The lines of a .jsonl file that contain one of `markers`, in order, before any JSON parsing. It looks for
/// the markers first and only then for the ends of their lines: history is mostly long lines nobody needs.
func jsonLines(_ data: Data, containing markers: [Data]) -> [Data] {
    data.withUnsafeBytes { bytes in
        guard let base = bytes.baseAddress else { return [] }
        let count = bytes.count
        func offset(of marker: Data, from start: Int) -> Int {
            marker.withUnsafeBytes { memmem(base + start, count - start, $0.baseAddress!, $0.count) }.map { base.distance(to: $0) } ?? count
        }
        var lines: [Data] = []
        var position = 0
        var next = markers.map { offset(of: $0, from: 0) }
        while let found = next.min(), found < count {
            var start = found
            while start > position, bytes[start - 1] != NEWLINE { start -= 1 }
            let end = memchr(base + found, Int32(NEWLINE), count - found).map { base.distance(to: $0) } ?? count
            lines.append(Data(bytes: base + start, count: end - start))
            position = end
            for (index, marker) in markers.enumerated() where next[index] < end { next[index] = offset(of: marker, from: end) }
        }
        return lines
    }
}

func snakeCaseDecoder() -> JSONDecoder {
    let decoder = JSONDecoder()
    decoder.keyDecodingStrategy = .convertFromSnakeCase
    return decoder
}
