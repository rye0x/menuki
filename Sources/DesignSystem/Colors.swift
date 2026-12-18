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

/// An account color slot. The actual color comes from the current theme (see Theme.swift).
enum AccentColor: String, Codable, CaseIterable, Identifiable {
    case butter, sage, lavender, sky, rose, mint, sand, charcoal

    var id: String { rawValue }

    /// The slot's color in the current theme.
    var color: Color { Theme.current.color(for: self) }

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
var calmColor: Color { AccentColor.mint.color }

/// The app's own highlight color in the current theme.
var themeAccent: Color { Theme.current.accent.color }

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

extension Color {
    /// Separate colors for light and dark mode, alpha included.
    init(lightColor: NSColor, darkColor: NSColor) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? darkColor : lightColor
        })
    }
}

/// Light mode follows Finder and System Settings: a white page with soft gray sections and no borders.
/// Dark mode keeps the glass, with a faint lift and a hairline for each card.
let PAGE_BACKGROUND = Color(lightColor: .white, darkColor: .clear)
let GLASS_CARD_FILL = Color(lightColor: .black.withAlphaComponent(0.04), darkColor: .white.withAlphaComponent(0.07))
let GLASS_CARD_STROKE = Color(lightColor: .clear, darkColor: .white.withAlphaComponent(0.08))
/// Small fills inside a card (tags, rows): white on the gray cards in light mode, a lift in dark mode.
let GLASS_INSET_FILL = Color(lightColor: .white.withAlphaComponent(0.9), darkColor: .white.withAlphaComponent(0.06))
let GLASS_INSET_FILL_ACTIVE = Color(lightColor: .white, darkColor: .white.withAlphaComponent(0.12))
