import Foundation

/// The days Menuki has a gift, every year. To add one, add a case, its words here, its backdrop in HolidayBackdrop
/// and a `bunny-<name>.png` in Resources/Holidays.
enum Holiday: String, CaseIterable {
    case christmas
    case newYear = "new-year"

    /// By the Mac's own clock, whatever calendar it shows: December 20 to 27, and January 1.
    static func on(_ date: Date, in timeZone: TimeZone = .current) -> Holiday? {
        let calendar = gregorian(timeZone)
        return switch (calendar.component(.month, from: date), calendar.component(.day, from: date)) {
        case (12, 20...27): .christmas
        case (1, 1): .newYear
        default: nil
        }
    }

    /// This year's gift, such as "christmas-2026". Each is announced and comes up once.
    func edition(on date: Date, in timeZone: TimeZone = .current) -> String {
        "\(rawValue)-\(Self.gregorian(timeZone).component(.year, from: date))"
    }

    var greeting: String {
        switch self {
        case .christmas: "Happy Christmas!"
        case .newYear: "Happy New Year!"
        }
    }

    var thanks: String {
        switch self {
        case .christmas: "Thank you for downloading Menuki."
        case .newYear: "Thank you for another year with Menuki."
        }
    }

    private static func gregorian(_ timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}
