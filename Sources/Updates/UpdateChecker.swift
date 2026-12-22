import AppKit

let CHECKS_FOR_UPDATES_KEY = "checksForUpdates"
let DOWNLOADS_UPDATES_KEY = "downloadsUpdates"
let LAST_UPDATE_CHECK_KEY = "lastUpdateCheck"
let LATEST_RELEASE_KEY = "latestRelease"
/// Where versions before 0.6.0 kept the latest release; removed on launch.
private let OLD_RELEASE_KEYS = ["latestReleaseVersion", "latestReleasePage"]
/// GitHub is asked at most this often; opening the panel more often reuses the last answer.
let UPDATE_CHECK_INTERVAL: TimeInterval = 24 * 3600
/// The installer's name in releases before 0.7.1. Newer ones still carry it, for Menuki 0.7.2 and older.
let OLD_INSTALLER_NAME = "Menuki.dmg"

struct Release: Codable, Equatable {
    let version: String
    let name: String
    let pageURL: URL
    var publishedAt: Date?
    var installerURL: URL?
    /// GitHub's checksum of the installer, "sha256:…".
    var installerDigest: String?
}

/// Where an update is in its life, from GitHub to replacing this app.
enum UpdateStatus: Equatable {
    case idle
    case checking
    case upToDate
    case available(Release)
    case downloading(Release)
    case downloaded(Release, file: URL)
    case installing(Release)

    var newerRelease: Release? {
        switch self {
        case .available(let release), .downloading(let release), .downloaded(let release, _), .installing(let release): return release
        case .idle, .checking, .upToDate: return nil
        }
    }
}

enum UpdateError: LocalizedError {
    case noInstaller
    case damagedDownload
    case http(Int)

    var errorDescription: String? {
        switch self {
        case .noInstaller: return "This release has no installer to download."
        case .damagedDownload: return "The download was damaged. Try again."
        case .http(let status): return "GitHub didn't send the installer (HTTP \(status))."
        }
    }
}

/// Reads GitHub's "latest release" reply, which never includes drafts or prereleases.
func parseLatestRelease(_ data: Data) -> Release? {
    guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let tag = json["tag_name"] as? String,
          let page = (json["html_url"] as? String).flatMap(URL.init(string:)),
          versionParts(tag) != nil else { return nil }
    let name = (json["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Menuki \(tag)"
    let version = String(tag.trimmingPrefix("v"))
    let installer = installerAsset(in: json["assets"] as? [[String: Any]] ?? [], version: version)
    return Release(version: version, name: name, pageURL: page,
                   publishedAt: parseDate(json["published_at"]),
                   installerURL: (installer?["browser_download_url"] as? String).flatMap(URL.init(string:)),
                   installerDigest: installer?["digest"] as? String)
}

/// "Menuki-0.7.3.dmg", or the old name when a release has only that.
private func installerAsset(in assets: [[String: Any]], version: String) -> [String: Any]? {
    let names = ["Menuki-\(version).dmg", OLD_INSTALLER_NAME]
    return names.lazy.compactMap { name in assets.first { $0["name"] as? String == name } }.first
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

/// "Menuki 0.5.3.dmg" in `folder`.
func installerFile(for release: Release, in folder: URL) -> URL {
    folder.appendingPathComponent("Menuki \(release.version).dmg")
}

/// Downloads the release's installer into `folder`, or reuses an intact one already there. The file is moved in
/// only once complete and matching GitHub's checksum.
func downloadInstaller(of release: Release, to folder: URL) async throws -> URL {
    guard let source = release.installerURL else { throw UpdateError.noInstaller }
    let destination = installerFile(for: release, in: folder)
    let isIntact = { (file: URL) in release.installerDigest.map { matchesDigest(file, $0) } ?? true }
    let isThere = FileManager.default.fileExists(atPath: destination.path)
    if isThere && isIntact(destination) { return destination }
    let (temporary, response) = try await URLSession.shared.download(from: source)
    if let status = (response as? HTTPURLResponse)?.statusCode, status != 200 { throw UpdateError.http(status) }
    guard isIntact(temporary) else { throw UpdateError.damagedDownload }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    if isThere { try FileManager.default.removeItem(at: destination) }
    try FileManager.default.moveItem(at: temporary, to: destination)
    return destination
}

/// Asks GitHub for Menuki's latest release, once a day when automatic checks are on or whenever asked,
/// downloads its installer when asked or when automatic downloads are on, and installs it when asked.
/// The latest release is saved, so a newer one is still shown after a restart.
@MainActor
final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()
    @Published private(set) var status = UpdateStatus.idle
    @Published private(set) var lastChecked: Date?
    @Published private(set) var problem: String?
    private let defaults = UserDefaults.standard
    /// Menuki's own cache folder: nobody needs the disk image once it's installed, and macOS clears old ones.
    private let downloadsFolder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent(PREFERENCES_DOMAIN)

    var newerRelease: Release? { status.newerRelease }
    private var checksAutomatically: Bool { defaults.object(forKey: CHECKS_FOR_UPDATES_KEY) as? Bool ?? true }
    private var downloadsAutomatically: Bool { defaults.bool(forKey: DOWNLOADS_UPDATES_KEY) }

    private init() {
        OLD_RELEASE_KEYS.forEach(defaults.removeObject)
        lastChecked = defaults.object(forKey: LAST_UPDATE_CHECK_KEY) as? Date
        if checksAutomatically, let saved = savedRelease() { status = updateStatus(for: saved) }
    }

    /// On opening the panel: asks GitHub once a day while automatic checks are on.
    func checkIfDue() async {
        guard !Demo.isEnabled, checksAutomatically, isUpdateCheckDue(lastCheck: lastChecked) else { return }
        await checkNow()
    }

    /// Asks GitHub now, for Check Now.
    func checkNow() async {
        if case .checking = status { return }
        let previous = status
        status = .checking
        problem = nil
        guard let latest = await fetchLatestRelease() else {
            status = previous
            problem = "Couldn't reach GitHub. Try again later."
            return
        }
        lastChecked = .now
        defaults.set(lastChecked, forKey: LAST_UPDATE_CHECK_KEY)
        defaults.set(try? JSONEncoder().encode(latest), forKey: LATEST_RELEASE_KEY)
        status = updateStatus(for: latest)
        if downloadsAutomatically { await download() }
    }

    /// Downloads the newer release's installer, ready to install.
    func download() async {
        guard case .available(let release) = status else { return }
        status = .downloading(release)
        problem = nil
        do {
            status = .downloaded(release, file: try await downloadInstaller(of: release, to: downloadsFolder))
        } catch {
            status = .available(release)
            problem = error.localizedDescription
        }
    }

    /// The whole update from one click: downloads it if needed, replaces this app and reopens it.
    func update() async {
        // A release saved by an older Menuki has no checksum to verify the download with.
        if status.newerRelease?.installerDigest == nil { await checkNow() }
        if case .available = status { await download() }
        guard case .downloaded(let release, let file) = status else { return }
        status = .installing(release)
        problem = nil
        if await install(release, from: file) {
            await reopen()
        } else {
            status = .downloaded(release, file: file)
            installByHand(file)
        }
    }

    private func install(_ release: Release, from file: URL) async -> Bool {
        guard let digest = release.installerDigest, matchesDigest(file, digest) else { return false }
        let app = Bundle.main.bundleURL
        let installation = Task.detached { try installUpdate(from: file, version: release.version, over: app) }
        return (try? await installation.value) != nil
    }

    private func reopen() async {
        do {
            try await relaunch(Bundle.main.bundleURL)
        } catch {
            status = .upToDate
            problem = "Menuki was updated. Quit and reopen it to use the new version."
        }
    }

    /// When Menuki can't replace itself: shows the disk image, and what to do, in the order that works.
    private func installByHand(_ file: URL) {
        problem = "Menuki couldn't replace itself. Quit Menuki, then drag the new one onto Applications and choose Replace."
        NSWorkspace.shared.open(file)
    }

    /// Turning automatic checks off hides a release found earlier; turning them on checks if due.
    func automaticChecksChanged() async {
        if checksAutomatically { await checkIfDue() } else if case .available = status { status = .idle }
    }

    private func updateStatus(for release: Release) -> UpdateStatus {
        guard isNewer(release.version, than: appVersion) else { return .upToDate }
        let file = installerFile(for: release, in: downloadsFolder)
        return FileManager.default.fileExists(atPath: file.path) ? .downloaded(release, file: file) : .available(release)
    }

    private func savedRelease() -> Release? {
        defaults.data(forKey: LATEST_RELEASE_KEY).flatMap { try? JSONDecoder().decode(Release.self, from: $0) }
    }
}

private func fetchLatestRelease() async -> Release? {
    var request = URLRequest(url: LATEST_RELEASE_API_URL, timeoutInterval: REQUEST_TIMEOUT)
    request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
    guard let (data, response) = try? await URLSession.shared.data(for: request),
          (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
    return parseLatestRelease(data)
}
