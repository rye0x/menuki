import Foundation

let MENU_BAR_STYLE_KEY = "menuBarStyle"
let MENU_BAR_METRIC_KEY = "menuBarMetric"

/// How each account is drawn in the menu bar.
enum MenuBarStyle: String, CaseIterable, Identifiable {
    case compactStacked, compactSide, labelPercent, iconPercent, iconOnly, percentReset, progressStacked, rings, battery, statusDot, summary

    var id: String { rawValue }

    var title: String {
        switch self {
        case .compactStacked: return "Compact stacked"
        case .compactSide: return "Compact, label beside"
        case .labelPercent: return "Label and percent"
        case .iconPercent: return "Icon and percent"
        case .iconOnly: return "Icon only"
        case .percentReset: return "Percent and reset"
        case .progressStacked: return "Progress bars"
        case .rings: return "Rings"
        case .battery: return "Battery"
        case .statusDot: return "Status dot"
        case .summary: return "Summary"
        }
    }

    var detail: String {
        switch self {
        case .compactStacked: return "Label, session, then week"
        case .compactSide: return "Label next to session over week"
        case .labelPercent: return "Small label over one limit"
        case .iconPercent: return "One limit next to the logo"
        case .iconOnly: return "Each service's logo"
        case .percentReset: return "One limit and its reset"
        case .progressStacked: return "Session bar over week bar"
        case .rings: return "Week outside, session inside"
        case .battery: return "What's left of one limit"
        case .statusDot: return "Green, amber or red, no numbers"
        case .summary: return "Only the account nearest a limit"
        }
    }

    /// Styles that show a single limit use the "Shows" choice.
    var usesMetric: Bool {
        switch self {
        case .labelPercent, .iconPercent, .percentReset, .battery, .summary: return true
        default: return false
        }
    }
}

/// Which limit single-limit styles show for each account.
enum MenuBarMetric: String, CaseIterable, Identifiable {
    case weekly, session, highest

    var id: String { rawValue }

    var title: String {
        switch self {
        case .weekly: return "Week"
        case .session: return "Session"
        case .highest: return "Closest to limit"
        }
    }
}
