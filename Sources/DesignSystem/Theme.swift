import SwiftUI

let THEME_KEY = "theme"
let APPEARANCE_KEY = "appearance"
let DEFAULT_APPEARANCE = AppearanceMode.dark

/// A color theme: the eight account colors, and which of them the app uses as its own accent.
/// Menuki is the default look. The others follow the published palettes of well-known open-source themes,
/// with each slot taking the theme's color nearest in hue (yellow, green, purple, blue, pink, teal, orange, neutral).
enum Theme: String, CaseIterable, Identifiable {
    case menuki, catppuccin, nord, dracula, gruvbox, solarized

    var id: String { rawValue }

    static var current: Theme { saved() }

    /// The saved theme, or Menuki when none is saved or the saved one no longer exists.
    static func saved(in defaults: UserDefaults = .standard) -> Theme {
        defaults.string(forKey: THEME_KEY).flatMap(Theme.init) ?? .menuki
    }

    var title: String {
        switch self {
        case .menuki: return "Menuki"
        case .catppuccin: return "Catppuccin"
        case .nord: return "Nord"
        case .dracula: return "Dracula"
        case .gruvbox: return "Gruvbox"
        case .solarized: return "Solarized"
        }
    }

    var detail: String {
        switch self {
        case .menuki: return "Soft pastels around the bunny's butter yellow"
        case .catppuccin: return "Latte by day, Mocha by night"
        case .nord: return "Cool arctic blues and muted frost"
        case .dracula: return "Vivid neon on deep purple"
        case .gruvbox: return "Warm retro earth tones"
        case .solarized: return "Precise, low-contrast classics"
        }
    }

    /// The slot the app uses for its own highlights, such as the selected style's outline.
    var accent: AccentColor {
        switch self {
        case .menuki: return .butter
        case .catppuccin: return .lavender
        case .nord: return .mint
        case .dracula: return .rose
        case .gruvbox: return .sand
        case .solarized: return .sky
        }
    }

    /// Light-mode and dark-mode hex values for each slot.
    func hex(for slot: AccentColor) -> (light: UInt32, dark: UInt32) {
        switch self {
        case .menuki: return Self.MENUKI[slot]!
        case .catppuccin: return Self.CATPPUCCIN[slot]!
        case .nord: return Self.NORD[slot]!
        case .dracula: return Self.DRACULA[slot]!
        case .gruvbox: return Self.GRUVBOX[slot]!
        case .solarized: return Self.SOLARIZED[slot]!
        }
    }

    func color(for slot: AccentColor) -> Color {
        let hex = hex(for: slot)
        return Color(light: hex.light, dark: hex.dark)
    }

    private static let MENUKI: [AccentColor: (light: UInt32, dark: UInt32)] = [
        .butter: (0xE9B730, 0xF7C948), .sage: (0x7FA872, 0x9FC892), .lavender: (0x8E87E6, 0xADA8FF),
        .sky: (0x5EA9BE, 0x85D1DB), .rose: (0xE58AA2, 0xF6A9BC), .mint: (0x5BB896, 0x86D9BA),
        .sand: (0xBF9C6B, 0xD9BC8E), .charcoal: (0x3A3A3C, 0xD8D8DC),
    ]
    /// catppuccin.com: Latte in light mode, Mocha in dark mode.
    private static let CATPPUCCIN: [AccentColor: (light: UInt32, dark: UInt32)] = [
        .butter: (0xDF8E1D, 0xF9E2AF), .sage: (0x40A02B, 0xA6E3A1), .lavender: (0x8839EF, 0xCBA6F7),
        .sky: (0x1E66F5, 0x89B4FA), .rose: (0xEA76CB, 0xF5C2E7), .mint: (0x179299, 0x94E2D5),
        .sand: (0xFE640B, 0xFAB387), .charcoal: (0x4C4F69, 0xCDD6F4),
    ]
    /// nordtheme.com: Aurora and Frost; Polar Night or Snow Storm for the neutral.
    private static let NORD: [AccentColor: (light: UInt32, dark: UInt32)] = [
        .butter: (0xEBCB8B, 0xEBCB8B), .sage: (0xA3BE8C, 0xA3BE8C), .lavender: (0xB48EAD, 0xB48EAD),
        .sky: (0x81A1C1, 0x81A1C1), .rose: (0xBF616A, 0xBF616A), .mint: (0x88C0D0, 0x88C0D0),
        .sand: (0xD08770, 0xD08770), .charcoal: (0x4C566A, 0xD8DEE9),
    ]
    /// draculatheme.com.
    private static let DRACULA: [AccentColor: (light: UInt32, dark: UInt32)] = [
        .butter: (0xF1FA8C, 0xF1FA8C), .sage: (0x50FA7B, 0x50FA7B), .lavender: (0xBD93F9, 0xBD93F9),
        .sky: (0x6272A4, 0x6272A4), .rose: (0xFF79C6, 0xFF79C6), .mint: (0x8BE9FD, 0x8BE9FD),
        .sand: (0xFFB86C, 0xFFB86C), .charcoal: (0x44475A, 0xF8F8F2),
    ]
    /// github.com/morhetz/gruvbox: the light palette's neutral colors in light mode, the dark palette's bright ones in dark mode.
    private static let GRUVBOX: [AccentColor: (light: UInt32, dark: UInt32)] = [
        .butter: (0xD79921, 0xFABD2F), .sage: (0x98971A, 0xB8BB26), .lavender: (0xB16286, 0xD3869B),
        .sky: (0x458588, 0x83A598), .rose: (0xCC241D, 0xFB4934), .mint: (0x689D6A, 0x8EC07C),
        .sand: (0xD65D0E, 0xFE8019), .charcoal: (0x3C3836, 0xEBDBB2),
    ]
    /// ethanschoonover.com/solarized: the accent colors are the same in both modes.
    private static let SOLARIZED: [AccentColor: (light: UInt32, dark: UInt32)] = [
        .butter: (0xB58900, 0xB58900), .sage: (0x859900, 0x859900), .lavender: (0x6C71C4, 0x6C71C4),
        .sky: (0x268BD2, 0x268BD2), .rose: (0xD33682, 0xD33682), .mint: (0x2AA198, 0x2AA198),
        .sand: (0xCB4B16, 0xCB4B16), .charcoal: (0x586E75, 0x93A1A1),
    ]
}

/// Light or dark for Menuki's own windows, or follow the system. New installs start in Dark.
enum AppearanceMode: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    static var current: AppearanceMode { saved() }

    static func saved(in defaults: UserDefaults = .standard) -> AppearanceMode {
        defaults.string(forKey: APPEARANCE_KEY).flatMap(AppearanceMode.init) ?? DEFAULT_APPEARANCE
    }

    var title: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }

    @MainActor func apply() {
        NSApplication.shared.appearance = nsAppearance
    }
}
