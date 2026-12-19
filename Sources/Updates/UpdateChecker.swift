import Foundation

let CHECKS_FOR_UPDATES_KEY = "checksForUpdates"
let LAST_UPDATE_CHECK_KEY = "lastUpdateCheck"
let LATEST_VERSION_KEY = "latestReleaseVersion"
let LATEST_PAGE_KEY = "latestReleasePage"
/// GitHub is asked at most this often; opening the panel more often reuses the last answer.
let UPDATE_CHECK_INTERVAL: TimeInterval = 24 * 3600

struct Release: Equatable {
    let version: String
    let pageURL: URL
}

/// Reads GitHub's "latest release" reply, which never includes drafts or prereleases.
func parseLatestRelease(_ data: Data) -> Release? {
    guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let tag = json["tag_name"] as? String,
          let page = (json["html_url"] as? String).flatMap(URL.init(string:)),
          versionParts(tag) != nil else { return nil }
    return Release(version: String(tag.trimmingPrefix("v")), pageURL: page)
}

/// "v0.10.1" is newer than "0.9.9". A version that isn't plain numbers is never treated as newer.
func isNewer(_ candidate: String, than current: String) -> Bool {
    guard let new = versionParts(candidate), let old = versionParts(current) else { return false }
    let length = max(new.count, old.count)
    let padded = { (parts: [Int]) in parts + Array(repeating: 0, count: length - parts.count) }
    for (newPart, oldPart) in zip(padded(new), padded(old)) where newPart != oldPart { return newPart > oldPart }
    return false
}

private func versionParts(_ version: String) -> [Int]? {
    let parts = version.trimmingPrefix("v").split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
    guard !parts.isEmpty, parts.allSatisfy({ $0 != nil }) else { return nil }
    return parts.compactMap { $0 }
}

/// Whether to ask GitHub again: once per UPDATE_CHECK_INTERVAL.
func isUpdateCheckDue(lastCheck: Date?, now: Date = .now) -> Bool {
    guard let lastCheck else { return true }
    return now.timeIntervalSince(lastCheck) >= UPDATE_CHECK_INTERVAL
}

/// Asks GitHub for Menuki's latest release, at most once a day, and shows a newer one in the panel and on
/// the About page. The latest release seen is saved, so the notice survives a restart until Menuki is updated.
@MainActor
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()
    @Published private(set) var newerRelease: Release?
    private let defaults = UserDefaults.standard

    private init() {
        newerRelease = savedRelease().flatMap(newer)
    }

    func checkIfDue() async {
        guard !Demo.isEnabled else { return }
        guard defaults.object(forKey: CHECKS_FOR_UPDATES_KEY) as? Bool ?? true else { newerRelease = nil; return }
        guard isUpdateCheckDue(lastCheck: defaults.object(forKey: LAST_UPDATE_CHECK_KEY) as? Date) else {
            newerRelease = savedRelease().flatMap(newer)
            return
        }
        guard let latest = await fetchLatestRelease() else { return }
        defaults.set(Date.now, forKey: LAST_UPDATE_CHECK_KEY)
        defaults.set(latest.version, forKey: LATEST_VERSION_KEY)
        defaults.set(latest.pageURL.absoluteString, forKey: LATEST_PAGE_KEY)
        newerRelease = newer(latest)
    }

    private func newer(_ release: Release) -> Release? {
        isNewer(release.version, than: appVersion) ? release : nil
    }

    private func savedRelease() -> Release? {
        guard defaults.object(forKey: CHECKS_FOR_UPDATES_KEY) as? Bool ?? true,
              let version = defaults.string(forKey: LATEST_VERSION_KEY),
              let page = defaults.string(forKey: LATEST_PAGE_KEY).flatMap(URL.init(string:)) else { return nil }
        return Release(version: version, pageURL: page)
    }
}

private func fetchLatestRelease() async -> Release? {
    var request = URLRequest(url: LATEST_RELEASE_API_URL, timeoutInterval: REQUEST_TIMEOUT)
    request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
    guard let (data, response) = try? await URLSession.shared.data(for: request),
          (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
    return parseLatestRelease(data)
}
