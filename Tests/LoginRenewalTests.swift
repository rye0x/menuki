import Foundation
import Testing

private struct FakeLogin { let expiresAt: Date? }

/// Runs in a temporary folder with a fake tool, so no real login or installed tool is touched.
private func fakeTool(_ script: String, in folder: TempFolder) throws -> URL {
    let tool = try folder.write("#!/bin/sh\n\(script)\n", to: "tool")
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
    return tool
}

@Suite("Renewing an expired login")
struct CurrentLoginTests {
    private let account = AccountConfig(name: "Work", menuLabel: "W", configDir: "/tmp/claude-work", accent: .lavender)
    private let expired = Date.now.addingTimeInterval(-60), valid = Date.now.addingTimeInterval(3600)

    /// Reads `logins` in order and counts the renewals.
    private func login(reading logins: [Date?], renew: @escaping () throws -> Void = {}) async throws -> (Date?, renewals: Int) {
        var unread = logins, renewals = 0
        let login = try await currentLogin(for: account, expiresAt: \FakeLogin.expiresAt,
                                           renew: { _ in renewals += 1; try renew() },
                                           read: { FakeLogin(expiresAt: unread.removeFirst()) })
        return (login.expiresAt, renewals)
    }

    @Test("A login that is still good, or has no known end, is left alone")
    func leavesGoodLogin() async throws {
        for end in [valid, nil] {
            let result = try await login(reading: [end])
            #expect(result.0 == end)
            #expect(result.renewals == 0)
        }
    }

    @Test("An expired login is renewed once and read again")
    func renews() async throws {
        let result = try await login(reading: [expired, valid])
        #expect(result.0 == valid)
        #expect(result.renewals == 1)
    }

    @Test("A login the tool couldn't renew is reported as expired")
    func stillExpired() async {
        #expect(await errorMessage { _ = try await login(reading: [expired, expired]) }
                == "Login expired. Open Claude Code for /tmp/claude-work once.")
    }

    @Test("A login is renewed shortly before it ends, and no earlier", arguments: [(240.0, 1), (330, 0)])
    func renewsEarly(secondsLeft: TimeInterval, renewals: Int) async throws {
        let ending = Date.now.addingTimeInterval(secondsLeft)
        let result = try await login(reading: [ending, valid])
        #expect(result.renewals == renewals)
        #expect(result.0 == (renewals == 0 ? ending : valid))
    }

    @Test("A login that still works is used when renewing it early fails")
    func earlyFailure() async throws {
        let ending = Date.now.addingTimeInterval(120)
        #expect(try await login(reading: [ending, ending]).0 == ending)
        #expect(try await login(reading: [ending]) { throw URLError(.notConnectedToInternet) }.0 == ending)
    }

    @Test("A login held by an open session is retried soon, even if the session lets go meanwhile", arguments: [false, true])
    func heldBySession(letsGo: Bool) async throws {
        let folder = try TempFolder()
        let lock = folder.url.appendingPathComponent(".oauth_refresh.lock")
        try FileManager.default.createDirectory(at: lock, withIntermediateDirectories: true)
        let held = AccountConfig(name: "Work", menuLabel: "W", configDir: folder.url.path, accent: .lavender)
        do {
            _ = try await currentLogin(for: held, expiresAt: \FakeLogin.expiresAt,
                                       renew: { _ in if letsGo { try FileManager.default.removeItem(at: lock) } },
                                       read: { FakeLogin(expiresAt: .distantPast) })
            Issue.record("Expected an error")
        } catch let error as UsageError {
            #expect(error.passesByItself)
            #expect(!error.isLoginProblem)
            #expect(error.localizedDescription.hasPrefix("An open Claude Code session is renewing this login."))
        }
    }

    @Test("Without a connection the problem is the connection, so it's retried soon")
    func offline() async {
        await #expect(throws: URLError.self) {
            try await login(reading: [expired, expired]) { throw URLError(.notConnectedToInternet) }
        }
    }
}

@Suite("The command that renews a login")
struct RenewalCommandTests {
    /// Notes each run's arguments and the folder it was pointed at.
    private func runs(version: String, configDir: String) throws -> [String] {
        let folder = try TempFolder()
        let log = folder.url.appendingPathComponent("log").path
        let tool = try fakeTool("""
            if [ "$1" = --version ]; then echo "\(version)"; exit; fi
            echo "$* in ${CLAUDE_CONFIG_DIR-default}" >> '\(log)'
            """, in: folder)
        let account = AccountConfig(name: "Work", menuLabel: "W", configDir: configDir, accent: .lavender)
        try runRenewal(try #require(Provider.claudeCode.loginRenewal), with: tool, for: account)
        let text = FileManager.default.contents(atPath: log).map { String(decoding: $0, as: UTF8.self) } ?? ""
        return text.split(separator: "\n").map(String.init)
    }

    @Test("Claude Code is asked for its status, in the account's own folder")
    func claudeFolder() throws {
        #expect(try runs(version: "2.1.356 (Claude Code)", configDir: "/tmp/claude-work/") == ["auth status in /tmp/claude-work"])
        #expect(try runs(version: "2.1.356 (Claude Code)", configDir: "") == ["auth status in default"])
    }

    @Test("A Claude Code that could lose a renewed login is never asked", arguments: [
        ("2.1.316 (Claude Code)", 0), ("2.1.317 (Claude Code)", 1), ("2.2.0 (Claude Code)", 1), ("", 0), ("error", 0),
    ])
    func claudeVersion(version: String, count: Int) throws {
        #expect(try runs(version: version, configDir: "").count == count)
    }

    @Test("Codex gets its three messages and is only let go once it has answered")
    func codexConversation() throws {
        let folder = try TempFolder()
        let log = folder.url.appendingPathComponent("log").path
        let tool = try fakeTool("""
            read a; read b; read c
            echo "$1 $CODEX_HOME" > '\(log)'; echo "$a" >> '\(log)'; echo "$b" >> '\(log)'; echo "$c" >> '\(log)'
            echo '{"id":1,"result":{}}'
            sleep 0.3; echo answered >> '\(log)'
            echo '{"id":2,"result":{}}'
            read end || echo "input ended" >> '\(log)'
            """, in: folder)
        let account = AccountConfig(name: "GPT", menuLabel: "G", provider: .codex, configDir: "/tmp/codex-work", accent: .lavender)
        try runRenewal(try #require(Provider.codex.loginRenewal), with: tool, for: account)
        let lines = try String(contentsOfFile: log, encoding: .utf8).split(separator: "\n").map(String.init)
        try #require(lines.count == 6)
        #expect(lines[0] == "app-server /tmp/codex-work")
        let messages = try lines[1...3].map { try #require(JSONSerialization.jsonObject(with: Data($0.utf8)) as? [String: Any]) }
        #expect(messages.map { $0["method"] as? String } == ["initialize", "initialized", "account/read"])
        #expect((messages[2]["params"] as? [String: Any])?["refreshToken"] as? Bool == true)
        #expect(lines[4...5] == ["answered", "input ended"])
    }

    @Test("Cursor and Gemini have no renewal command")
    func noCommand() {
        #expect(Provider.cursor.loginRenewal == nil)
        #expect(Provider.gemini.loginRenewal == nil)
    }
}

@Suite("Running a tool")
struct ToolRunnerTests {
    @Test("A tool that quits without reading its input is an ordinary failure")
    func quitsEarly() throws {
        let folder = try TempFolder()
        let long = ToolConversation(input: String(repeating: "x", count: 200_000), reply: "never")
        let result = try runTool(try fakeTool("exit 4", in: folder), arguments: [], conversation: long, timeout: 10)
        #expect(result.status == 4)
    }

    @Test("A tool that logs more than a pipe holds still finishes")
    func longErrors() throws {
        let folder = try TempFolder()
        let result = try runTool(try fakeTool("head -c 300000 /dev/zero >&2; echo done", in: folder), arguments: [], timeout: 10)
        #expect(result.status == 0)
        #expect(result.errors.utf8.count == 300_000)
        #expect(String(decoding: result.output, as: UTF8.self) == "done\n")
    }

    @Test("Many tools at once all finish", .timeLimit(.minutes(1)))
    func manyAtOnce() async throws {
        let folder = try TempFolder()
        let tool = try fakeTool("sleep 0.2; echo done", in: folder)
        let count = ProcessInfo.processInfo.activeProcessorCount * 3
        let finished = try await withThrowingTaskGroup(of: Int32.self) { group in
            for _ in 0..<count { group.addTask { try runTool(tool, arguments: [], timeout: 30).status } }
            return try await group.reduce(into: [Int32]()) { $0.append($1) }
        }
        #expect(finished == Array(repeating: 0, count: count))
    }

    @Test("A tool that never answers is stopped")
    func neverAnswers() throws {
        let folder = try TempFolder()
        let started = Date.now
        let result = try runTool(try fakeTool("exec sleep 20", in: folder), arguments: [],
                                 conversation: ToolConversation(input: "hello\n", reply: "never"), timeout: 0.3)
        #expect(result.status != 0)
        #expect(Date.now.timeIntervalSince(started) < 10)
    }
}
