import Foundation

/// Google shows Gemini limits only through its Antigravity command-line tool; `usage --json` needs this version.
let ANTIGRAVITY_MIN_VERSION = "1.5.22"
let ANTIGRAVITY_USAGE_ARGUMENTS = ["usage", "--json"]
let ANTIGRAVITY_TIMEOUT: TimeInterval = 30
/// A queue of its own: on a shared one, the time limit waits its turn behind other work and may never come.
private let TIMEOUT_QUEUE = DispatchQueue(label: "menuki.antigravity-timeout")
/// Where the installer, Homebrew and manual installs put `agy`. Apps opened from Finder don't get the shell's PATH.
let ANTIGRAVITY_LOCATIONS = ["~/.local/bin/agy", "/opt/homebrew/bin/agy", "/usr/local/bin/agy"]
/// The tool keeps its login in the Keychain and names no account outside it.
let GEMINI_UNNAMED_LOGIN = "Google account"

struct ToolOutput {
    let status: Int32
    let output: Data
    let errors: String
}

func findAntigravity(in locations: [String] = ANTIGRAVITY_LOCATIONS) -> URL? {
    locations.map { ($0 as NSString).expandingTildeInPath }
        .first(where: FileManager.default.isExecutableFile)
        .map(URL.init(fileURLWithPath:))
}

/// Runs Google's own tool, unmodified, to print the limits. The only command Menuki runs besides macOS's
/// `security`; it reads and changes nothing, and Menuki never sees the login.
func runAntigravityUsage(_ tool: URL, timeout: TimeInterval = ANTIGRAVITY_TIMEOUT) throws -> ToolOutput {
    let process = Process()
    process.executableURL = tool
    process.arguments = ANTIGRAVITY_USAGE_ARGUMENTS
    process.currentDirectoryURL = FileManager.default.temporaryDirectory
    process.environment = ["HOME": NSHomeDirectory(), "USER": NSUserName(), "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
                           "AGY_CLI_DISABLE_AUTO_UPDATE": "true"]
    let output = Pipe(), errors = Pipe()
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = output
    process.standardError = errors
    try process.run()
    let stop = DispatchWorkItem { process.terminate() }
    TIMEOUT_QUEUE.asyncAfter(deadline: .now() + timeout, execute: stop)
    let outputData = output.fileHandleForReading.readDataToEndOfFile()
    let errorData = errors.fileHandleForReading.readDataToEndOfFile()
    process.waitUntilExit()
    stop.cancel()
    return ToolOutput(status: process.terminationStatus, output: outputData, errors: String(decoding: errorData, as: UTF8.self))
}

// MARK: - Usage response

/// The parts of `agy usage --json` Menuki reads.
private struct AntigravityUsage: Decodable {
    struct Command: Decodable { let data: Limits }
    struct Limits: Decodable { let groups: [Group] }
    struct Group: Decodable { let buckets: [Bucket] }
    struct Bucket: Decodable {
        let id: String
        let disabled: Bool?
        let remainingFraction: Double?
        let resetTime: String?
    }

    let command: Command
}

/// Antigravity also serves Claude and GPT models, which have limits of their own. Limits it adds later still
/// show, with a title made from their ID.
private func geminiWindow(id: String, percent: Double, resetsAt: Date?) -> UsageWindow {
    let (kind, title): (WindowKind, String) = switch id {
    case "gemini-5h": (.session, "Current session")
    case "gemini-weekly": (.weekly, "Current week")
    case "gemini-argon-wtu-weekly": (.other, "Current week (Argon)")
    case "3p-5h": (.other, "Current session (Other)")
    case "3p-weekly": (.other, "Current week (Other)")
    default: (.other, id.replacingOccurrences(of: "-", with: " ").capitalized)
    }
    return UsageWindow(id: id, kind: kind, title: title, percent: percent, resetsAt: resetsAt)
}

func parseGeminiUsage(_ data: Data) throws -> [UsageWindow] {
    guard let usage = try? snakeCaseDecoder().decode(AntigravityUsage.self, from: data) else { throw UsageError.badResponse }
    let windows = usage.command.data.groups.flatMap(\.buckets).compactMap { bucket -> UsageWindow? in
        guard bucket.disabled != true, let remaining = bucket.remainingFraction else { return nil }
        // An unused limit reports 1970 as its reset time.
        let reset = parseDate(bucket.resetTime).flatMap { $0.timeIntervalSince1970 > 0 ? $0 : nil }
        return geminiWindow(id: bucket.id, percent: (1 - remaining) * 100, resetsAt: reset)
    }
    guard !windows.isEmpty else { throw UsageError.badResponse }
    return sortedWindows(windows)
}

func geminiWindows(from result: ToolOutput) throws -> [UsageWindow] {
    if result.status == 0 { return try parseGeminiUsage(result.output) }
    if result.errors.localizedCaseInsensitiveContains("sign in") {
        throw UsageError.notSignedIn(tool: Provider.gemini.toolName, folder: Provider.gemini.defaultFolder)
    }
    if result.errors.contains("unexpected argument") { throw UsageError.needsTool(ANTIGRAVITY_REQUIREMENT) }
    throw UsageError.badResponse
}

let ANTIGRAVITY_REQUIREMENT = "Antigravity CLI \(ANTIGRAVITY_MIN_VERSION) or later"

func fetchGeminiUsage() async throws -> FetchResult {
    guard let tool = findAntigravity() else { throw UsageError.needsTool(ANTIGRAVITY_REQUIREMENT) }
    let result = try await Task.detached { try runAntigravityUsage(tool) }.value
    return .success(plan: nil, windows: try geminiWindows(from: result))
}
