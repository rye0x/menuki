import Foundation
import Testing

/// Settings as Tokki 0.2.x saved them: the accounts list as JSON text, and preferences of several types.
private let TOKKI_SETTINGS: [String: Any] = [
    "accounts": #"[{"id":"6F1C2D3E-0000-4000-8000-000000000001","name":"Work","menuLabel":"W","provider":"claudeCode","configDir":"","accent":"sage","showsInMenuBar":true}]"#,
    "theme": "nord",
    "notifyWarnAtPercent": 75,
    "notificationsEnabled": false,
]

@Suite("Importing Tokki settings")
struct TokkiImportTests {
    /// A private preferences domain per test, removed afterwards, so the real settings are never touched.
    private func withDefaults(_ body: (UserDefaults) throws -> Void) rethrows {
        let suite = "menuki-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults)
    }

    @Test("First launch copies every Tokki setting, accounts included")
    func copiesEverything() throws {
        try withDefaults { defaults in
            #expect(importTokkiSettings(TOKKI_SETTINGS, into: defaults) == 4)
            #expect(defaults.string(forKey: "theme") == "nord")
            #expect(defaults.integer(forKey: "notifyWarnAtPercent") == 75)
            #expect(defaults.object(forKey: "notificationsEnabled") as? Bool == false)
            let accounts = try #require(defaults.string(forKey: "accounts").flatMap(SavedAccounts.decode))
            #expect(accounts.accounts.map(\.name) == ["Work"])
        }
    }

    @Test("A setting Menuki already has is never overwritten")
    func keepsMenukiSettings() {
        withDefaults { defaults in
            defaults.set("dracula", forKey: "theme")
            #expect(importTokkiSettings(TOKKI_SETTINGS, into: defaults) == 3)
            #expect(defaults.string(forKey: "theme") == "dracula")
        }
    }

    @Test("It runs once: later launches copy nothing, even if Tokki's settings change")
    func runsOnce() {
        withDefaults { defaults in
            importTokkiSettings(TOKKI_SETTINGS, into: defaults)
            defaults.removeObject(forKey: "theme")
            #expect(importTokkiSettings(["theme": "gruvbox", "extra": 1], into: defaults) == 0)
            #expect(defaults.object(forKey: "theme") == nil)
            #expect(defaults.object(forKey: "extra") == nil)
        }
    }

    @Test("A Mac that never had Tokki starts fresh, and later Tokki settings aren't imported")
    func noTokki() {
        withDefaults { defaults in
            #expect(importTokkiSettings(nil, into: defaults) == 0)
            #expect(defaults.bool(forKey: IMPORTED_TOKKI_SETTINGS_KEY))
            #expect(importTokkiSettings(TOKKI_SETTINGS, into: defaults) == 0)
            #expect(defaults.object(forKey: "accounts") == nil)
        }
    }

    @Test("A theme chosen while the app was Tokki, saved as \"tokki\", is still the default Menuki theme")
    func savedThemeName() {
        withDefaults { defaults in
            defaults.set("tokki", forKey: THEME_KEY)
            #expect(Theme.saved(in: defaults) == .menuki)
        }
    }
}
