import AppKit
import CryptoKit
import Security

let APP_FILE_NAME = "Menuki.app"
let HDIUTIL_PATH = "/usr/bin/hdiutil"

/// Why an update couldn't put itself in place. Nothing has been changed when one of these is thrown.
enum InstallError: Error, Equatable {
    /// The app runs from a place it can't be replaced in: a disk image, or macOS's temporary copy of a new download.
    case notReplaceable
    case cannotOpenDiskImage
    /// The disk image holds something other than the expected version of this app, or its signature is broken.
    case unexpectedApp
}

/// Whether the file is exactly the one GitHub has, by the "sha256:…" checksum in its release.
func matchesDigest(_ file: URL, _ digest: String) -> Bool {
    guard let data = try? Data(contentsOf: file, options: .mappedIfSafe) else { return false }
    return "sha256:" + SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() == digest.lowercased()
}

/// Replaces `app` with the one in `diskImage`, after checking it's the same app, at `version`, with an intact
/// signature. The swap is one step, so there's a working app at every moment.
func installUpdate(from diskImage: URL, version: String, over app: URL) throws {
    guard isReplaceable(app) else { throw InstallError.notReplaceable }
    let files = FileManager.default
    let staging = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
    defer { try? files.removeItem(at: staging) }
    let newApp = staging.appendingPathComponent(app.lastPathComponent)
    try withDiskImage(diskImage) { volume in
        try files.copyItem(at: volume.appendingPathComponent(APP_FILE_NAME), to: newApp)
    }
    guard isApp(newApp, sameAs: app, version: version), hasIntactSignature(newApp) else { throw InstallError.unexpectedApp }
    _ = try files.replaceItemAt(app, withItemAt: newApp)
}

/// Opens the app now at `app` and quits this one.
@MainActor
func relaunch(_ app: URL) async throws {
    let configuration = NSWorkspace.OpenConfiguration()
    configuration.createsNewApplicationInstance = true
    configuration.activates = false
    _ = try await NSWorkspace.shared.openApplication(at: app, configuration: configuration)
    NSApp.terminate(nil)
}

private func isReplaceable(_ app: URL) -> Bool {
    let files = FileManager.default
    return files.isWritableFile(atPath: app.path)
        && files.isWritableFile(atPath: app.deletingLastPathComponent().path)
        && !app.path.contains("/AppTranslocation/")
}

private func isApp(_ newApp: URL, sameAs app: URL, version: String) -> Bool {
    guard let identifier = infoValue("CFBundleIdentifier", of: app) else { return false }
    return infoValue("CFBundleIdentifier", of: newApp) == identifier
        && infoValue("CFBundleShortVersionString", of: newApp) == version
}

/// Read from the file: Bundle would answer from its cache after the app is replaced.
private func infoValue(_ key: String, of app: URL) -> String? {
    NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))?[key] as? String
}

private func hasIntactSignature(_ app: URL) -> Bool {
    var code: SecStaticCode?
    guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code else { return false }
    let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate | kSecCSCheckNestedCode)
    return SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess
}

/// Opens the disk image out of sight, and closes it again whatever happens.
private func withDiskImage(_ diskImage: URL, _ body: (URL) throws -> Void) throws {
    let volume = FileManager.default.temporaryDirectory.appendingPathComponent("menuki-update-\(UUID().uuidString)")
    guard runHdiutil("attach", diskImage.path, "-nobrowse", "-readonly", "-mountpoint", volume.path) else {
        throw InstallError.cannotOpenDiskImage
    }
    defer { _ = runHdiutil("detach", volume.path, "-force") }
    try body(volume)
}

private func runHdiutil(_ arguments: String...) -> Bool {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: HDIUTIL_PATH)
    process.arguments = arguments
    process.standardInput = FileHandle.nullDevice
    process.standardOutput = FileHandle.nullDevice
    process.standardError = FileHandle.nullDevice
    guard (try? process.run()) != nil else { return false }
    process.waitUntilExit()
    return process.terminationStatus == 0
}
