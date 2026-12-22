import Foundation
import Testing

/// Output shapes follow the fixtures in OpenUsage's tests (github.com/robinebers/openusage).
private func usage(_ buckets: String) -> Data {
    Data(#"{"status":"SUCCESS","command":{"name":"usage","data":{"groups":[{"name":"Models","buckets":[\#(buckets)]}]}}}"#.utf8)
}

@Suite("Gemini usage output")
struct GeminiUsageTests {
    @Test("What remains becomes what is used, with Gemini's own limits first")
    func mapsLimits() throws {
        let windows = try parseGeminiUsage(usage(#"""
            {"id":"3p-weekly","window":"weekly","remaining_fraction":0.25},
            {"id":"3p-5h","window":"5h","remaining_fraction":0.5,"reset_time":"2026-12-07T01:02:03.500Z"},
            {"id":"gemini-argon-wtu-weekly","window":"weekly","remaining_fraction":0.75},
            {"id":"gemini-weekly","window":"weekly","remaining_fraction":0},
            {"id":"gemini-5h","window":"5h","remaining_fraction":1,"reset_time":"1970-01-01T00:00:00Z"}
            """#))
        #expect(windows.prefix(2).map(\.title) == ["Current session", "Current week"])
        #expect(windows.prefix(2).map(\.kind) == [.session, .weekly])
        let percents = Dictionary(uniqueKeysWithValues: windows.map { ($0.title, $0.percent) })
        #expect(percents == ["Current session": 0, "Current week": 100, "Current week (Argon)": 25,
                             "Current session (Other)": 50, "Current week (Other)": 75])
        #expect(windows[0].resetsAt == nil, "1970 means the limit hasn't been used")
        #expect(windows.first { $0.id == "3p-5h" }?.resetsAt == instant("2026-12-07T01:02:03Z").addingTimeInterval(0.5))
    }

    @Test("A limit Google adds later still shows; a disabled one doesn't")
    func unknownAndDisabled() throws {
        let windows = try parseGeminiUsage(usage(#"{"id":"gemini-monthly","remaining_fraction":0.5},{"id":"3p-5h","disabled":true}"#))
        #expect(windows.map(\.title) == ["Gemini Monthly"])
    }

    @Test("Output without any limits is rejected", arguments: ["", "not json", "{}", #"{"command":{"data":{"groups":[]}}}"#])
    func badOutput(text: String) {
        #expect(errorMessage { _ = try parseGeminiUsage(Data(text.utf8)) } == "Unexpected response from the usage service.")
    }

    @Test("A failed run says what to do", arguments: [
        ("Please sign in to view account usage", "No Antigravity login in ~/.gemini/antigravity-cli."),
        (#"error: unexpected argument "usage""#, "Install or update Antigravity CLI 1.5.22 or later."),
        ("network down", "Unexpected response from the usage service."),
    ])
    func failures(errors: String, message: String) {
        let result = ToolOutput(status: 1, output: Data(), errors: errors)
        #expect(errorMessage { _ = try geminiWindows(from: result) } == message)
    }
}

@Suite("Running Antigravity")
struct AntigravityToolTests {
    private func fakeTool(_ script: String, in folder: TempFolder) throws -> URL {
        let tool = try folder.write("#!/bin/sh\n\(script)\n", to: "agy")
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tool.path)
        return tool
    }

    @Test("It is asked only for usage, and its output, errors and status come back")
    func runsUsage() throws {
        let folder = try TempFolder()
        let result = try runAntigravityUsage(try fakeTool(#"echo "$*"; echo problem >&2; exit 3"#, in: folder))
        #expect(String(decoding: result.output, as: UTF8.self) == "usage --json\n")
        #expect(result.errors == "problem\n")
        #expect(result.status == 3)
    }

    @Test("A tool that hangs is stopped")
    func stopsHangingTool() throws {
        let folder = try TempFolder()
        let started = Date.now
        let result = try runAntigravityUsage(try fakeTool("exec sleep 20", in: folder), timeout: 0.3)
        #expect(result.status != 0)
        #expect(Date.now.timeIntervalSince(started) < 10)
    }

    @Test("The first installed copy is used; none means not installed")
    func findsTool() throws {
        let folder = try TempFolder()
        let tool = try fakeTool("true", in: folder)
        let notExecutable = try folder.write("", to: "plain/agy")
        #expect(findAntigravity(in: ["/missing/agy", notExecutable.path, tool.path])?.path == tool.path)
        #expect(findAntigravity(in: ["/missing/agy"]) == nil)
    }
}
