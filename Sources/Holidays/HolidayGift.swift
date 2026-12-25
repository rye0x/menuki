import Foundation

let SEEN_GIFT_KEY = "seenGift"

/// Menuki's holiday gift: a notification and a row in the panel until it's seen, and a greeting in front of Settings
/// the first time they open.
/// `open -n build/Menuki.app --args --demo --holiday new-year` shows one on any day, and doesn't remember that it was seen.
@MainActor
final class HolidayGift: ObservableObject {
    static let shared = HolidayGift()

    /// The greeting is in front of Settings.
    @Published var isShown = false
    @Published private var seenEdition: String?
    private let preview: Holiday?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, arguments: [String] = CommandLine.arguments) {
        self.defaults = defaults
        preview = arguments.firstIndex(of: "--holiday").flatMap { arguments.dropFirst($0 + 1).first }.flatMap(Holiday.init)
        seenEdition = preview == nil ? defaults.string(forKey: SEEN_GIFT_KEY) : nil
    }

    /// Nil on ordinary days, and in demo mode, so the README's recordings look the same all year.
    func holiday(on date: Date = .now) -> Holiday? {
        preview ?? (Demo.isEnabled ? nil : Holiday.on(date))
    }

    /// Today's holiday until its gift has been in front of Settings once.
    func unseen(on date: Date = .now) -> Holiday? {
        holiday(on: date).flatMap { $0.edition(on: date) == seenEdition ? nil : $0 }
    }

    func markSeen(on date: Date = .now) {
        seenEdition = holiday(on: date)?.edition(on: date)
        if preview == nil { defaults.set(seenEdition, forKey: SEEN_GIFT_KEY) }
    }
}
