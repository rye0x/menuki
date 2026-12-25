import Foundation

let OPENED_GIFT_KEY = "openedGift"

/// Menuki's holiday gift: a notification and a row in the panel until it's opened, and a greeting in front of Settings.
/// `open -n build/Menuki.app --args --demo --holiday new-year` shows one on any day, and doesn't remember that it was opened.
@MainActor
final class HolidayGift: ObservableObject {
    static let shared = HolidayGift()

    /// The greeting is in front of Settings.
    @Published var isShown = false
    @Published private var openedEdition: String?
    private let preview: Holiday?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, arguments: [String] = CommandLine.arguments) {
        self.defaults = defaults
        preview = arguments.firstIndex(of: "--holiday").flatMap { arguments.dropFirst($0 + 1).first }.flatMap(Holiday.init)
        openedEdition = preview == nil ? defaults.string(forKey: OPENED_GIFT_KEY) : nil
    }

    /// Nil on ordinary days, and in demo mode, so the README's recordings look the same all year.
    func holiday(on date: Date = .now) -> Holiday? {
        preview ?? (Demo.isEnabled ? nil : Holiday.on(date))
    }

    /// Today's holiday while its gift is still wrapped.
    func unopened(on date: Date = .now) -> Holiday? {
        holiday(on: date).flatMap { $0.edition(on: date) == openedEdition ? nil : $0 }
    }

    func markOpened(on date: Date = .now) {
        openedEdition = holiday(on: date)?.edition(on: date)
        if preview == nil { defaults.set(openedEdition, forKey: OPENED_GIFT_KEY) }
    }
}
