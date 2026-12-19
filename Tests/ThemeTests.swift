import AppKit
import Testing

/// A private preferences store for one test, removed afterwards, so tests never touch the user's settings.
private final class ScratchDefaults {
    let name = "menuki-tests-\(UUID().uuidString)"
    let defaults: UserDefaults

    init() { defaults = UserDefaults(suiteName: name)! }
    deinit { defaults.removePersistentDomain(forName: name) }
}

@Suite("Themes")
struct ThemeTests {
    @Test("The default Menuki theme keeps the exact colors from before themes existed")
    func menukiUnchanged() {
        // Values from Colors.swift before themes were added (git: AccentColor.color in v0.2.0 work).
        let original: [AccentColor: (UInt32, UInt32)] = [
            .butter: (0xE9B730, 0xF7C948), .sage: (0x7FA872, 0x9FC892), .lavender: (0x8E87E6, 0xADA8FF),
            .sky: (0x5EA9BE, 0x85D1DB), .rose: (0xE58AA2, 0xF6A9BC), .mint: (0x5BB896, 0x86D9BA),
            .sand: (0xBF9C6B, 0xD9BC8E), .charcoal: (0x3A3A3C, 0xD8D8DC),
        ]
        for slot in AccentColor.allCases {
            let hex = Theme.menuki.hex(for: slot)
            #expect(hex.light == original[slot]!.0 && hex.dark == original[slot]!.1, "\(slot) changed")
        }
        #expect(Theme.menuki.accent == .butter)
    }

    @Test("Every theme defines all eight colors", arguments: Theme.allCases)
    func completePalettes(theme: Theme) {
        // hex(for:) would crash on a missing slot, so reaching every slot proves the palette is complete.
        let colors = AccentColor.allCases.map { theme.hex(for: $0) }
        #expect(colors.count == AccentColor.allCases.count)
        #expect(Set(colors.map(\.light)).count >= 7, "\(theme) repeats too many light colors")
    }

    @Test("Menuki is the default and first; names are unique")
    func defaults() {
        #expect(Theme.allCases.first == .menuki)
        #expect(Set(Theme.allCases.map(\.title)).count == Theme.allCases.count)
        #expect(Theme.allCases.allSatisfy { !$0.detail.isEmpty })
    }

    @Test("The saved theme is read back; nothing saved or an unknown name falls back to Menuki")
    func savedTheme() {
        let scratch = ScratchDefaults()
        #expect(Theme.saved(in: scratch.defaults) == .menuki)
        scratch.defaults.set("nord", forKey: THEME_KEY)
        #expect(Theme.saved(in: scratch.defaults) == .nord)
        scratch.defaults.set("a-theme-from-the-future", forKey: THEME_KEY)
        #expect(Theme.saved(in: scratch.defaults) == .menuki)
    }
}

@Suite("Appearance mode")
struct AppearanceModeTests {
    @Test("System follows macOS; Light and Dark force Menuki's windows")
    func appearances() {
        #expect(AppearanceMode.system.nsAppearance == nil)
        #expect(AppearanceMode.light.nsAppearance?.name == .aqua)
        #expect(AppearanceMode.dark.nsAppearance?.name == .darkAqua)
    }

    /// New installs start in Dark (product decision, December 18, 2026); a saved choice always wins.
    @Test("Dark is the default when nothing or something unknown is saved; a saved mode wins")
    func savedMode() {
        let scratch = ScratchDefaults()
        #expect(AppearanceMode.saved(in: scratch.defaults) == .dark)
        scratch.defaults.set("system", forKey: APPEARANCE_KEY)
        #expect(AppearanceMode.saved(in: scratch.defaults) == .system)
        scratch.defaults.set("light", forKey: APPEARANCE_KEY)
        #expect(AppearanceMode.saved(in: scratch.defaults) == .light)
        scratch.defaults.set("sepia", forKey: APPEARANCE_KEY)
        #expect(AppearanceMode.saved(in: scratch.defaults) == .dark)
    }
}
