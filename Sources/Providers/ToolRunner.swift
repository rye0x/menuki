import Foundation

/// A queue of its own: on a shared one, the time limit waits its turn behind other work and may never come.
private let TIMEOUT_QUEUE = DispatchQueue(label: "menuki.tool-timeout")
private let SYSTEM_PATH = "/usr/bin:/bin:/usr/sbin:/sbin"

struct ToolOutput {
    let status: Int32
    let output: Data
    let errors: String
}

/// Text to type to a tool that keeps running until its input ends. The input ends once `reply` is in the output.
struct ToolConversation {
    let input: String
    let reply: String
}

/// The first of `locations` that can be run. Apps opened from Finder don't get the shell's PATH.
func findTool(in locations: [String]) -> URL? {
    locations.map { ($0 as NSString).expandingTildeInPath }
        .first(where: FileManager.default.isExecutableFile)
        .map(URL.init(fileURLWithPath:))
}

/// Runs a provider's own tool with a clean environment and waits for it, up to `timeout`.
func runTool(_ tool: URL, arguments: [String], environment: [String: String] = [:],
             conversation: ToolConversation? = nil, timeout: TimeInterval) throws -> ToolOutput {
    let process = Process()
    process.executableURL = tool
    process.arguments = arguments
    process.currentDirectoryURL = FileManager.default.temporaryDirectory
    // Tools installed with npm need the `node` that sits next to them.
    let base = ["HOME": NSHomeDirectory(), "USER": NSUserName(),
                "PATH": "\(tool.deletingLastPathComponent().path):\(SYSTEM_PATH)"]
    process.environment = base.merging(environment) { $1 }
    let input = Pipe(), output = Pipe(), errors = Pipe()
    process.standardInput = conversation == nil ? FileHandle.nullDevice : input
    process.standardOutput = output
    process.standardError = errors
    try process.run()

    let stop = DispatchWorkItem { process.terminate() }
    TIMEOUT_QUEUE.asyncAfter(deadline: .now() + timeout, execute: stop)
    // Read next to the output, or a tool that logs a lot fills this pipe and waits forever.
    let errorData = readInBackground(errors.fileHandleForReading)
    let outputData = conversation.map { converse($0, input: input.fileHandleForWriting, output: output.fileHandleForReading) }
        ?? output.fileHandleForReading.readDataToEndOfFile()
    let errorText = String(decoding: errorData(), as: UTF8.self)
    process.waitUntilExit()
    stop.cancel()
    return ToolOutput(status: process.terminationStatus, output: outputData, errors: errorText)
}

/// Starts reading `file` to its end; calling the result waits for it. Uses a thread of its own: a shared queue has
/// none to give while several tools are being waited for, and all would hang.
private func readInBackground(_ file: FileHandle) -> () -> Data {
    var data = Data()
    let isRead = DispatchSemaphore(value: 0)
    Thread.detachNewThread {
        data = file.readDataToEndOfFile()
        isRead.signal()
    }
    return {
        isRead.wait()
        return data
    }
}

private func converse(_ conversation: ToolConversation, input: FileHandle, output: FileHandle) -> Data {
    // A tool that has already quit must cause an error here, not a signal that ends Menuki.
    _ = fcntl(input.fileDescriptor, F_SETNOSIGPIPE, 1)
    try? input.write(contentsOf: Data(conversation.input.utf8))
    let reply = Data(conversation.reply.utf8)
    var received = Data(), isInputOpen = true
    while case let chunk = output.availableData, !chunk.isEmpty {
        received.append(chunk)
        if isInputOpen, received.range(of: reply) != nil {
            try? input.close()
            isInputOpen = false
        }
    }
    if isInputOpen { try? input.close() }
    return received
}
