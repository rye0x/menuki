import Foundation
import Testing

/// Real signed apps and disk images, made with the same macOS tools a release uses. One at a time: each waits
/// on those tools, and together they would hold up every other test on a small machine.
@Suite("Installing an update", .serialized)
struct UpdateInstallerTests {
    @discardableResult
    private func run(_ tool: String, _ arguments: String...) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        return process.terminationStatus
    }

    private func makeApp(_ path: String, version: String, identifier: String = "test.menuki", in folder: TempFolder) throws -> URL {
        try folder.write("""
            <?xml version="1.0" encoding="UTF-8"?><plist version="1.0"><dict>
            <key>CFBundleIdentifier</key><string>\(identifier)</string><key>CFBundleExecutable</key><string>Menuki</string>
            <key>CFBundlePackageType</key><string>APPL</string><key>CFBundleShortVersionString</key><string>\(version)</string>
            </dict></plist>
            """, to: "\(path)/Contents/Info.plist")
        let app = folder.url.appendingPathComponent(path)
        try folder.write("logo", to: "\(path)/Contents/Resources/logo.txt")
        try FileManager.default.createDirectory(at: app.appendingPathComponent("Contents/MacOS"), withIntermediateDirectories: true)
        try FileManager.default.copyItem(atPath: "/usr/bin/true", toPath: app.appendingPathComponent("Contents/MacOS/Menuki").path)
        try #require(try run("/usr/bin/codesign", "--force", "--sign", "-", app.path) == 0)
        return app
    }

    private func makeDiskImage(of folder: String, in temp: TempFolder) throws -> URL {
        let image = temp.url.appendingPathComponent("update.dmg")
        try #require(try run("/usr/bin/hdiutil", "create", "-srcfolder", temp.url.appendingPathComponent(folder).path,
                             "-volname", "Menuki", "-fs", "HFS+", "-format", "UDZO", image.path) == 0)
        return image
    }

    private func version(of app: URL) -> String? {
        NSDictionary(contentsOf: app.appendingPathComponent("Contents/Info.plist"))?["CFBundleShortVersionString"] as? String
    }

    @Test("The new version takes the old one's place, signed and complete, with nothing left behind")
    func replaces() throws {
        let temp = try TempFolder()
        let app = try makeApp("Applications/Menuki.app", version: "0.3.0", in: temp)
        _ = try makeApp("new/Menuki.app", version: "0.4.0", in: temp)
        try installUpdate(from: makeDiskImage(of: "new", in: temp), version: "0.4.0", over: app)
        #expect(version(of: app) == "0.4.0")
        #expect(try run("/usr/bin/codesign", "--verify", "--strict", app.path) == 0)
        #expect(try FileManager.default.contentsOfDirectory(atPath: app.deletingLastPathComponent().path) == ["Menuki.app"])
    }

    @Test("Another app, or another version, is refused and the old one stays",
          arguments: [("0.4.0", "someone.else"), ("0.3.9", "test.menuki")])
    func refusesOtherApps(newVersion: String, identifier: String) throws {
        let temp = try TempFolder()
        let app = try makeApp("Applications/Menuki.app", version: "0.3.0", in: temp)
        _ = try makeApp("new/Menuki.app", version: newVersion, identifier: identifier, in: temp)
        let image = try makeDiskImage(of: "new", in: temp)
        #expect(throws: InstallError.unexpectedApp) { try installUpdate(from: image, version: "0.4.0", over: app) }
        #expect(version(of: app) == "0.3.0")
    }

    @Test("An app changed after it was signed is refused and the old one stays")
    func refusesTampering() throws {
        let temp = try TempFolder()
        let app = try makeApp("Applications/Menuki.app", version: "0.3.0", in: temp)
        _ = try makeApp("new/Menuki.app", version: "0.4.0", in: temp)
        try temp.write("changed", to: "new/Menuki.app/Contents/Resources/logo.txt")
        let image = try makeDiskImage(of: "new", in: temp)
        #expect(throws: InstallError.unexpectedApp) { try installUpdate(from: image, version: "0.4.0", over: app) }
        #expect(version(of: app) == "0.3.0")
    }

    @Test("A file that isn't a disk image, and a place that can't be written to, change nothing")
    func cannotInstall() throws {
        let temp = try TempFolder()
        let app = try makeApp("Applications/Menuki.app", version: "0.3.0", in: temp)
        let notAnImage = try temp.write("not a disk image", to: "update.dmg")
        #expect(throws: InstallError.cannotOpenDiskImage) { try installUpdate(from: notAnImage, version: "0.4.0", over: app) }

        let folder = app.deletingLastPathComponent().path
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder) }
        #expect(throws: InstallError.notReplaceable) { try installUpdate(from: notAnImage, version: "0.4.0", over: app) }
        #expect(version(of: app) == "0.3.0")
    }
}
