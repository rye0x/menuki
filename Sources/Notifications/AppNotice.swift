import Foundation

/// How often Menuki looks for something to tell. GitHub is still asked only once a day.
private let NOTICE_INTERVAL: Duration = .seconds(1800)

/// News about Menuki itself, posted as a macOS notification. Clicking it opens the place in Settings it's about.
struct AppNotice: Equatable {
    enum Kind: String {
        case update, gift
    }

    let kind: Kind
    /// Each edition is posted once: a version for updates, "christmas-2026" for a gift.
    let edition: String
    let title: String
    let body: String

    static func update(to version: String) -> AppNotice {
        AppNotice(kind: .update, edition: version, title: "Menuki \(version) is available", body: "Click to update.")
    }

    static func gift(for holiday: Holiday, on date: Date = .now) -> AppNotice {
        AppNotice(kind: .gift, edition: holiday.edition(on: date), title: holiday.greeting, body: "Menuki has a gift for you.")
    }

    private var lastEditionKey: String { "lastNotice.\(kind.rawValue)" }

    func isPosted(in defaults: UserDefaults = .standard) -> Bool {
        defaults.string(forKey: lastEditionKey) == edition
    }

    func markPosted(in defaults: UserDefaults = .standard) {
        defaults.set(edition, forKey: lastEditionKey)
    }
}

/// Checks for updates and posts news from launch on, so it arrives without opening Menuki,
/// also right after an update relaunches it and soon after the Mac wakes.
@MainActor
func startNotices() {
    guard !Demo.isEnabled else { return }
    Task {
        while !Task.isCancelled {
            await UpdateChecker.shared.checkIfDue()
            let update = UpdateChecker.shared.newerRelease.map { AppNotice.update(to: $0.version) }
            let gift = HolidayGift.shared.unopened().map { AppNotice.gift(for: $0) }
            for notice in [update, gift].compactMap({ $0 }) {
                await Notifier.shared.post(notice)
            }
            try? await Task.sleep(for: NOTICE_INTERVAL)
        }
    }
}
