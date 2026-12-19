import Foundation
import Testing

/// The fields Menuki reads, in the shape GitHub's "get the latest release" endpoint returns them.
private func releaseJSON(tag: Any, page: Any = "https://github.com/rye0x/menuki/releases/tag/v0.3.0") -> Data {
    Data(json(["tag_name": tag, "html_url": page, "name": "Menuki", "draft": false, "prerelease": false,
               "assets": [["name": "Menuki.dmg"]]]).utf8)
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

    @Test("GitHub's latest release gives the version and its page")
    func parsesRelease() throws {
        let release = try #require(parseLatestRelease(releaseJSON(tag: "v0.3.0")))
        #expect(release == Release(version: "0.3.0", pageURL: URL(string: "https://github.com/rye0x/menuki/releases/tag/v0.3.0")!))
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
