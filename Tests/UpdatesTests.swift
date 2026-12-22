import Foundation
import Testing

/// The fields Menuki reads, in the shape GitHub's "get the latest release" endpoint returns them.
private let PAGE = "https://github.com/rye0x/menuki/releases/tag/v0.3.0"
private let DMG = "https://github.com/rye0x/menuki/releases/download/v0.3.0/Menuki.dmg"

private func releaseJSON(tag: Any, page: Any = PAGE, name: Any = "Menuki v0.3.0",
                         assets: [[String: Any]] = [["name": "Menuki.zip", "browser_download_url": "https://example.com/Menuki.zip"],
                                                    ["name": "Menuki.dmg", "browser_download_url": DMG, "digest": "sha256:ab12"]]) -> Data {
    Data(json(["tag_name": tag, "html_url": page, "name": name, "published_at": "2026-12-21T13:11:35Z",
               "draft": false, "prerelease": false, "assets": assets]).utf8)
}

@Suite("Update check")
struct UpdateTests {
    @Test("Newer versions are found number by number, not as text", arguments: [
        ("0.2.2", "0.2.1"), ("v0.3.0", "0.2.9"), ("0.10.0", "0.9.9"), ("1.0", "0.99.99"), ("0.2.2.1", "0.2.2"), ("v1.0.0", "v0.2.2"),
    ])
    func newer(candidate: String, current: String) {
        #expect(isNewer(candidate, than: current))
    }

    @Test("The same or an older version is never offered", arguments: [
        ("0.2.2", "0.2.2"), ("v0.2.2", "0.2.2"), ("0.2", "0.2.0"), ("0.2.1", "0.2.2"), ("0.9.9", "0.10.0"),
    ])
    func notNewer(candidate: String, current: String) {
        #expect(!isNewer(candidate, than: current))
    }

    @Test("A version that isn't plain numbers is never offered", arguments: ["0.3.0-beta", "nightly", "", "v", "0..3", "–"])
    func oddVersions(candidate: String) {
        #expect(!isNewer(candidate, than: "0.2.2"))
        #expect(!isNewer("0.3.0", than: candidate))
    }

    @Test("GitHub's latest release gives the version, name, page, date and the .dmg to download")
    func parsesRelease() throws {
        let release = try #require(parseLatestRelease(releaseJSON(tag: "v0.3.0")))
        #expect(release == Release(version: "0.3.0", name: "Menuki v0.3.0", pageURL: URL(string: PAGE)!,
                                   publishedAt: instant("2026-12-21T13:11:35Z"), installerURL: URL(string: DMG)!, installerDigest: "sha256:ab12"))
    }

    @Test("The installer named after the version is preferred; the old name still works; another version's never does", arguments: [
        (["Menuki.dmg", "Menuki-0.3.0.zip", "Menuki-0.3.0.dmg"], "Menuki-0.3.0.dmg"),
        (["Menuki.zip", "Menuki.dmg"], "Menuki.dmg"),
        (["Menuki-0.2.9.dmg", "Menuki-0.3.0.zip"], nil),
    ])
    func picksInstaller(names: [String], expected: String?) throws {
        let assets = names.map { ["name": $0, "browser_download_url": "https://example.com/\($0)"] }
        let release = try #require(parseLatestRelease(releaseJSON(tag: "v0.3.0", assets: assets)))
        #expect(release.installerURL?.lastPathComponent == expected)
    }

    @Test("A release without a name is named after its tag, and one without a .dmg has nothing to download")
    func missingNameAndInstaller() throws {
        let release = try #require(parseLatestRelease(releaseJSON(tag: "v0.3.0", name: "", assets: [["name": "Menuki.zip"]])))
        #expect(release.name == "Menuki v0.3.0")
        #expect(release.installerURL == nil)
    }

    @Test("A saved release reads back the same")
    func savedRelease() throws {
        let release = try #require(parseLatestRelease(releaseJSON(tag: "v0.3.0")))
        #expect(try JSONDecoder().decode(Release.self, from: JSONEncoder().encode(release)) == release)
    }

    @Test("A reply without a usable tag or page is ignored", arguments: [
        releaseJSON(tag: "latest"), releaseJSON(tag: 3), releaseJSON(tag: "v0.3.0", page: 42),
        Data(json(["message": "Not Found"]).utf8), Data("not json".utf8), Data(),
    ])
    func rejectsBadReplies(data: Data) {
        #expect(parseLatestRelease(data) == nil)
    }

    @Test("GitHub is asked at most once a day")
    func oncePerDay() {
        let now = instant("2026-12-18T12:00:00-05:00")
        #expect(isUpdateCheckDue(lastCheck: nil, now: now))
        #expect(!isUpdateCheckDue(lastCheck: now.addingTimeInterval(-3600), now: now))
        #expect(!isUpdateCheckDue(lastCheck: now.addingTimeInterval(-UPDATE_CHECK_INTERVAL + 1), now: now))
        #expect(isUpdateCheckDue(lastCheck: now.addingTimeInterval(-UPDATE_CHECK_INTERVAL), now: now))
        #expect(isUpdateCheckDue(lastCheck: now.addingTimeInterval(-3 * UPDATE_CHECK_INTERVAL), now: now))
    }
}

@Suite("Update download")
struct UpdateDownloadTests {
    private func release(installer: URL?, digest: String? = nil) -> Release {
        Release(version: "0.3.0", name: "Menuki v0.3.0", pageURL: URL(string: PAGE)!, installerURL: installer, installerDigest: digest)
    }

    @Test("The installer is saved as \"Menuki <version>.dmg\" with the release's bytes")
    func downloads() async throws {
        let source = try TempFolder(), downloads = try TempFolder()
        let installer = try source.write("disk image", to: "Menuki.dmg")
        let file = try await downloadInstaller(of: release(installer: installer), to: downloads.url)
        #expect(file.lastPathComponent == "Menuki 0.3.0.dmg")
        #expect(try String(contentsOf: file, encoding: .utf8) == "disk image")
    }

    @Test("An installer already there is reused, not downloaded again")
    func reusesDownload() async throws {
        let source = try TempFolder(), downloads = try TempFolder()
        try downloads.write("already here", to: "Menuki 0.3.0.dmg")
        let file = try await downloadInstaller(of: release(installer: source.url.appendingPathComponent("missing.dmg")), to: downloads.url)
        #expect(try String(contentsOf: file, encoding: .utf8) == "already here")
    }

    /// From `printf 'disk image' | shasum -a 256`.
    private static let DIGEST = "sha256:0bb2f0f3ed953c47d835a7adaefd95afa328e30a5c80fdce417dd12b014ad602"

    @Test("A download that doesn't match GitHub's checksum is refused and not kept")
    func damagedDownload() async throws {
        let source = try TempFolder(), downloads = try TempFolder()
        let installer = try source.write("disk imag", to: "Menuki.dmg")
        let message = await errorMessage { _ = try await downloadInstaller(of: release(installer: installer, digest: Self.DIGEST), to: downloads.url) }
        #expect(message == "The download was damaged. Try again.")
        #expect(try FileManager.default.contentsOfDirectory(atPath: downloads.url.path).isEmpty)
    }

    @Test("A damaged leftover is downloaded again")
    func replacesDamagedLeftover() async throws {
        let source = try TempFolder(), downloads = try TempFolder()
        let installer = try source.write("disk image", to: "Menuki.dmg")
        try downloads.write("half", to: "Menuki 0.3.0.dmg")
        let file = try await downloadInstaller(of: release(installer: installer, digest: Self.DIGEST), to: downloads.url)
        #expect(try String(contentsOf: file, encoding: .utf8) == "disk image")
    }

    @Test("A release without an installer says so")
    func noInstaller() async throws {
        let downloads = try TempFolder()
        let message = await errorMessage { _ = try await downloadInstaller(of: release(installer: nil), to: downloads.url) }
        #expect(message == "This release has no installer to download.")
    }
}
