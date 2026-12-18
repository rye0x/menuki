import Foundation
import Testing

private func window(_ id: String, _ percent: Double, title: String = "Current week", resetsAt: Date? = nil) -> UsageWindow {
    UsageWindow(id: id, kind: .weekly, title: title, percent: percent, resetsAt: resetsAt)
}

private func kinds(_ before: Double, _ after: Double, preferences: NotificationPreferences = NotificationPreferences()) -> [UsageAlert.Kind] {
    usageAlerts(from: [window("seven_day", before)], to: [window("seven_day", after)], preferences: preferences).map(\.kind)
}

@Suite("Usage alerts")
struct UsageAlertTests {
    @Test("The first fetch after launch or a login change never notifies")
    func firstFetchIsSilent() {
        #expect(usageAlerts(from: [], to: [window("seven_day", 100)], preferences: NotificationPreferences()).isEmpty)
    }

    @Test("Crossing the warning line notifies once", arguments: [(89.9, 90.0), (10, 95), (0, 99.9)])
    func nearing(before: Double, after: Double) {
        #expect(kinds(before, after) == [.nearing])
    }

    @Test("Staying on the same side of every line is silent", arguments: [(90.0, 95.0), (95, 92), (10, 89.9), (60, 3), (100, 100), (100, 130)])
    func noCrossing(before: Double, after: Double) {
        #expect(kinds(before, after).isEmpty)
    }

    @Test("Reaching the limit notifies as reached, not also as nearing", arguments: [(80.0, 100.0), (99.9, 100), (0, 104), (95, 100)])
    func reached(before: Double, after: Double) {
        #expect(kinds(before, after) == [.reached])
    }

    @Test("Dropping back under the line after coming close is a reset", arguments: [(95.0, 3.0), (100, 0), (90, 89.9)])
    func reset(before: Double, after: Double) {
        #expect(kinds(before, after) == [.reset])
    }

    @Test("Resets are silent when turned off")
    func resetOff() {
        var preferences = NotificationPreferences()
        preferences.notifiesResets = false
        #expect(kinds(95, 3, preferences: preferences).isEmpty)
        #expect(kinds(89, 91, preferences: preferences) == [.nearing])
    }

    @Test("The warning line follows the setting", arguments: [(50, 49.0, 50.0), (75, 74.9, 75), (90, 89, 90)])
    func warnLine(warnAt: Int, before: Double, after: Double) {
        var preferences = NotificationPreferences()
        preferences.warnAtPercent = warnAt
        #expect(kinds(before, after, preferences: preferences) == [.nearing])
        #expect(kinds(after, before, preferences: preferences) == [.reset])
    }

    @Test("Windows are matched by id, not position, and a new window is silent")
    func matchesByID() {
        let old = [window("five_hour", 10, title: "Current session"), window("seven_day", 85)]
        let new = [window("seven_day", 91), window("five_hour", 10, title: "Current session"),
                   window("seven_day_opus", 100, title: "Current week (Opus)")]
        let alerts = usageAlerts(from: old, to: new, preferences: NotificationPreferences())
        #expect(alerts == [UsageAlert(kind: .nearing, windowTitle: "Current week", percent: 91, resetsAt: nil)])
    }

    @Test("Every window that crosses gets its own alert")
    func severalWindows() {
        let old = [window("five_hour", 95, title: "Current session"), window("seven_day", 70)]
        let new = [window("five_hour", 0, title: "Current session"), window("seven_day", 100)]
        let alerts = usageAlerts(from: old, to: new, preferences: NotificationPreferences())
        #expect(alerts.map(\.kind) == [.reset, .reached])
        #expect(alerts.map(\.windowTitle) == ["Current session", "Current week"])
    }
}

@Suite("Alert text")
struct AlertTextTests {
    private func alert(_ kind: UsageAlert.Kind, _ percent: Double, resetsAt: Date? = nil) -> UsageAlert {
        UsageAlert(kind: kind, windowTitle: "Current week", percent: percent, resetsAt: resetsAt)
    }

    @Test("Each kind names the account, the limit and the rounded percentage")
    func titles() {
        #expect(alertText(alert(.nearing, 90.6), accountName: "Work") == ("Work: 91% of Current week used", "Pace yourself."))
        #expect(alertText(alert(.reached, 100), accountName: "Work") == ("Work: Current week limit reached", "You've used 100%."))
        #expect(alertText(alert(.reset, 2.4), accountName: "Work") == ("Work: Current week reset", "You're back to 2% used."))
    }

    @Test("A future reset time is given; a past one is left out")
    func resetTime() {
        let future = alertText(alert(.reached, 100, resetsAt: .now.addingTimeInterval(3 * 3600)), accountName: "Work").body
        #expect(future.hasPrefix("Resets ") && future.hasSuffix("."))
        #expect(alertText(alert(.nearing, 92, resetsAt: .now.addingTimeInterval(-60)), accountName: "Work").body == "Pace yourself.")
    }
}

@Suite("Notification preferences")
struct NotificationPreferencesTests {
    /// A private preferences domain per test, removed afterwards, so the real settings are never touched.
    private func withDefaults(_ body: (UserDefaults) throws -> Void) rethrows {
        let suite = "tokki-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults)
    }

    @Test("Nothing saved yet: on, warn at 90%, resets on, Glass")
    func defaults() {
        withDefaults { defaults in
            #expect(NotificationPreferences.load(from: defaults) == NotificationPreferences(isEnabled: true, warnAtPercent: 90,
                                                                                            notifiesResets: true, sound: "Glass"))
        }
    }

    @Test("Saved choices load")
    func savedChoices() {
        withDefaults { defaults in
            defaults.set(false, forKey: NOTIFICATIONS_ENABLED_KEY)
            defaults.set(75, forKey: NOTIFY_WARN_AT_KEY)
            defaults.set(false, forKey: NOTIFY_RESETS_KEY)
            defaults.set("Submarine", forKey: NOTIFICATION_SOUND_KEY)
            #expect(NotificationPreferences.load(from: defaults) == NotificationPreferences(isEnabled: false, warnAtPercent: 75,
                                                                                            notifiesResets: false, sound: "Submarine"))
        }
    }

    @Test("Values this version doesn't offer fall back to the defaults")
    func unknownValues() {
        withDefaults { defaults in
            defaults.set(42, forKey: NOTIFY_WARN_AT_KEY)
            defaults.set("Not A Sound", forKey: NOTIFICATION_SOUND_KEY)
            defaults.set("yes", forKey: NOTIFICATIONS_ENABLED_KEY)
            let preferences = NotificationPreferences.load(from: defaults)
            #expect(preferences.warnAtPercent == 90)
            #expect(preferences.sound == "Glass")
            #expect(preferences.isEnabled)
        }
    }

    @Test("Accounts share the default sound unless they pick their own", arguments: [
        (String?.none, "Hero"), ("Ping", "Ping"), ("None", "None"), ("Deleted Sound", "Hero"),
    ])
    func soundPerAccount(own: String?, expected: String) {
        var preferences = NotificationPreferences()
        preferences.sound = "Hero"
        let account = AccountConfig(name: "Work", menuLabel: "W", accent: .sage, notificationSound: own)
        #expect(preferences.sound(for: account) == expected)
    }

    @Test("Every offered sound ships with macOS")
    func soundsExist() {
        for sound in SYSTEM_SOUNDS {
            #expect(FileManager.default.fileExists(atPath: "/System/Library/Sounds/\(sound).aiff"), "\(sound)")
        }
        #expect(SOUND_CHOICES.first == SILENT_SOUND)
        #expect(SOUND_CHOICES.contains(DEFAULT_NOTIFICATION_SOUND))
    }
}
