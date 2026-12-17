import SwiftUI

extension Color {
    /// A color with separate light and dark mode values, given as 0xRRGGBB.
    init(light: UInt32, dark: UInt32) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            let value = isDark ? dark : light
            return NSColor(srgbRed: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255,
                           blue: CGFloat(value & 0xFF) / 255, alpha: 1)
        })
    }
}

/// Soft palette built around the bunny's butter yellow.
enum AccentColor: String, Codable, CaseIterable, Identifiable {
    case butter, sage, lavender, sky, rose, mint, sand, charcoal

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .butter: return Color(light: 0xE9B730, dark: 0xF7C948)
        case .sage: return Color(light: 0x7FA872, dark: 0x9FC892)
        case .lavender: return Color(light: 0x8E87E6, dark: 0xADA8FF)
        case .sky: return Color(light: 0x5EA9BE, dark: 0x85D1DB)
        case .rose: return Color(light: 0xE58AA2, dark: 0xF6A9BC)
        case .mint: return Color(light: 0x5BB896, dark: 0x86D9BA)
        case .sand: return Color(light: 0xBF9C6B, dark: 0xD9BC8E)
        case .charcoal: return Color(light: 0x3A3A3C, dark: 0xD8D8DC)
        }
    }

    /// System colors saved by version 1 map to their closest palette color.
    private static let LEGACY_NAMES: [String: AccentColor] = [
        "teal": .mint, "indigo": .lavender, "blue": .sky, "purple": .lavender,
        "pink": .rose, "orange": .sand, "green": .sage,
    ]

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = AccentColor(rawValue: raw) ?? Self.LEGACY_NAMES[raw] ?? .butter
    }
}

let WARNING_PERCENT: Double = 75
let DANGER_PERCENT: Double = 90
let INK = Color(light: 0x262626, dark: 0x262626)
let WARN = Color(light: 0xE08A1E, dark: 0xF2A541)
let DANGER = Color(light: 0xD9473F, dark: 0xF26B63)

/// Calm color for "plenty left" where an account's own color doesn't apply.
let OK_COLOR = AccentColor.mint.color

/// The account's own color until a limit is close, then amber and red.
func meterColor(_ percent: Double, tint: Color) -> Color {
    if percent >= DANGER_PERCENT { return DANGER }
    if percent >= WARNING_PERCENT { return WARN }
    return tint
}

/// Amber or red near a limit; nil while there is room.
func warningColor(_ percent: Double?) -> Color? {
    guard let percent, percent >= WARNING_PERCENT else { return nil }
    return meterColor(percent, tint: .primary)
}
