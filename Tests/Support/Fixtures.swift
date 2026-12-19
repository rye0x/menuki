import Foundation
import Testing

/// A folder of its own for one test, removed when the test ends.
final class TempFolder {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("menuki-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit { try? FileManager.default.removeItem(at: url) }

    @discardableResult
    func write(_ text: String, to path: String, modified: Date? = nil) throws -> URL {
        let file = url.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
        if let modified { try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: file.path) }
        return file
    }
}

func json(_ object: Any) -> String {
    String(decoding: try! JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]), as: UTF8.self)
}

func jsonLines(_ objects: [[String: Any]]) -> String {
    objects.map(json).joined(separator: "\n") + "\n"
}

/// An unsigned JSON Web Token carrying `claims`, as Codex stores them.
func makeJWT(_ claims: [String: Any]) -> String {
    let payload = Data(json(claims).utf8).base64EncodedString()
        .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
    return "eyJhbGciOiJub25lIn0.\(payload).signature"
}

/// A fixed instant from an ISO 8601 string with an offset, e.g. "2026-03-08T01:30:00-05:00".
func instant(_ text: String) -> Date {
    let formatter = ISO8601DateFormatter()
    guard let date = formatter.date(from: text) else { fatalError("Bad test date \(text)") }
    return date
}

/// The message a throwing call fails with, or nil when it doesn't throw.
func errorMessage(_ body: () throws -> Void) -> String? {
    do { try body(); return nil } catch { return error.localizedDescription }
}

func errorMessage(_ body: () async throws -> Void) async -> String? {
    do { try await body(); return nil } catch { return error.localizedDescription }
}

func isClose(_ a: Double?, _ b: Double, tolerance: Double = 1e-9) -> Bool {
    guard let a else { return false }
    return abs(a - b) <= tolerance
}

let US_ENGLISH = Locale(identifier: "en_US")
