import AppKit
import Testing

private func window(_ id: String, _ percent: Double, title: String = "Current week", resetsAt: Date? = nil) -> UsageWindow {
    UsageWindow(id: id, kind: .weekly, title: title, percent: percent, resetsAt: resetsAt)
}

private func kinds(_ before: Double, _ after: Double, rules: AlertRules = AlertRules()) -> [UsageAlert.Kind] {
    usageAlerts(from: [window("seven_day", before)], to: [window("seven_day", after)], rules: rules).map(\.kind)
}

private func rules(refill: RefillAlert, warnAt: Int = DEFAULT_WARN_AT_PERCENT) -> AlertRules {
    AlertRules(warnAtPercent: warnAt, refill: refill)
}

@Suite("Usage alerts")
struct UsageAlertTests {
    @Test("The first fetch after launch or a login change never notifies")
    func firstFetchIsSilent() {
        #expect(usageAlerts(from: [], to: [window("seven_day", 100)], rules: rules(refill: .always)).isEmpty)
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

    @Test("After a close call: dropping back under the line after passing it is a refill", arguments: [(95.0, 3.0), (100, 0), (90, 89.9)])
    func refillAfterCloseCall(before: Double, after: Double) {
        #expect(kinds(before, after) == [.refilled])
    }

    @Test("After a close call: a refill that never passed the line is silent", arguments: [(60.0, 3.0), (89.9, 0), (3, 0)])
    func quietRefill(before: Double, after: Double) {
        #expect(kinds(before, after, rules: rules(refill: .afterCloseCall)).isEmpty)
    }

    @Test("Every time: any drop in usage is a refill", arguments: [(60.0, 3.0), (3, 0), (0.5, 0), (95, 3), (100, 0)])
    func refillEveryTime(before: Double, after: Double) {
        #expect(kinds(before, after, rules: rules(refill: .always)) == [.refilled])
    }

    @Test("Every time: usage that stays put or grows is not a refill", arguments: [(0.0, 0.0), (40, 40), (3, 12)])
    func noRefillWithoutDrop(before: Double, after: Double) {
        #expect(kinds(before, after, rules: rules(refill: .always)).isEmpty)
    }

    @Test("Off: refills are silent, warnings still come")
    func refillOff() {
        #expect(kinds(95, 3, rules: rules(refill: .off)).isEmpty)
        #expect(kinds(40, 0, rules: rules(refill: .off)).isEmpty)
        #expect(kinds(89, 91, rules: rules(refill: .off)) == [.nearing])
        #expect(kinds(95, 100, rules: rules(refill: .off)) == [.reached])
    }

    @Test("The warning line follows the setting", arguments: [(50, 49.0, 50.0), (75, 74.9, 75), (90, 89, 90)])
    func warnLine(warnAt: Int, before: Double, after: Double) {
        let lineRules = rules(refill: .afterCloseCall, warnAt: warnAt)
        #expect(kinds(before, after, rules: lineRules) == [.nearing])
        #expect(kinds(after, before, rules: lineRules) == [.refilled])
    }

    @Test("Windows are matched by id, not position, and a new window is silent")
    func matchesByID() {
        let old = [window("five_hour", 10, title: "Current session"), window("seven_day", 85)]
        let new = [window("seven_day", 91), window("five_hour", 10, title: "Current session"),
                   window("seven_day_opus", 100, title: "Current week (Opus)")]
        let alerts = usageAlerts(from: old, to: new, rules: AlertRules())
        #expect(alerts == [UsageAlert(kind: .nearing, windowTitle: "Current week", percent: 91, resetsAt: nil)])
    }

    @Test("Every window that crosses gets its own alert")
    func severalWindows() {
        let old = [window("five_hour", 95, title: "Current session"), window("seven_day", 70)]
        let new = [window("five_hour", 0, title: "Current session"), window("seven_day", 100)]
        let alerts = usageAlerts(from: old, to: new, rules: AlertRules())
        #expect(alerts.map(\.kind) == [.refilled, .reached])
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
        #expect(alertText(alert(.refilled, 2.4), accountName: "Work") == ("Work: Current week refilled", "Your tokens are back. You're at 2% used."))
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
        let suite = "menuki-tests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(defaults)
    }

    @Test("Nothing saved yet: on, warn at 90%, refills after a close call, the Menuki voice")
    func defaults() {
        withDefaults { defaults in
            #expect(NotificationPreferences.load(from: defaults) == NotificationPreferences(isEnabled: true, warnAtPercent: 90,
                                                                                            refill: .afterCloseCall, sound: "Menuki"))
        }
    }

    @Test("Saved choices load")
    func savedChoices() {
        withDefaults { defaults in
            defaults.set(false, forKey: NOTIFICATIONS_ENABLED_KEY)
            defaults.set(75, forKey: NOTIFY_WARN_AT_KEY)
            defaults.set("always", forKey: NOTIFY_REFILL_KEY)
            defaults.set("Submarine", forKey: NOTIFICATION_SOUND_KEY)
            #expect(NotificationPreferences.load(from: defaults) == NotificationPreferences(isEnabled: false, warnAtPercent: 75,
                                                                                            refill: .always, sound: "Submarine"))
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
            #expect(preferences.sound == "Menuki")
            #expect(preferences.isEnabled)
        }
    }

    @Test("The on/off switch saved before v0.2.4 carries over", arguments: [(false, RefillAlert.off), (true, .afterCloseCall)])
    func legacyResetSwitch(wasOn: Bool, expected: RefillAlert) {
        withDefaults { defaults in
            defaults.set(wasOn, forKey: LEGACY_NOTIFY_RESETS_KEY)
            #expect(NotificationPreferences.load(from: defaults).refill == expected)
        }
    }

    @Test("A refill choice saved now wins over the old switch; an unknown one falls back to it")
    func refillChoiceWins() {
        withDefaults { defaults in
            defaults.set(false, forKey: LEGACY_NOTIFY_RESETS_KEY)
            defaults.set("always", forKey: NOTIFY_REFILL_KEY)
            #expect(NotificationPreferences.load(from: defaults).refill == .always)
            defaults.set("sometimes", forKey: NOTIFY_REFILL_KEY)
            #expect(NotificationPreferences.load(from: defaults).refill == .off)
        }
    }

    @Test("Accounts follow the default refill choice unless they pick their own", arguments: [
        (RefillAlert?.none, RefillAlert.afterCloseCall), (.off, .off), (.always, .always), (.afterCloseCall, .afterCloseCall),
    ])
    func refillPerAccount(own: RefillAlert?, expected: RefillAlert) {
        var preferences = NotificationPreferences()
        preferences.warnAtPercent = 75
        let account = AccountConfig(name: "Work", menuLabel: "W", accent: .sage, refillAlert: own)
        #expect(preferences.rules(for: account) == AlertRules(warnAtPercent: 75, refill: expected))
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

    @Test("Every offered sound exists: the Mac's ship with macOS, Menuki's are in Resources/Sounds")
    func soundsExist() {
        for sound in SYSTEM_SOUNDS {
            #expect(FileManager.default.fileExists(atPath: "/System/Library/Sounds/\(sound).aiff"), "\(sound)")
        }
        for sound in MENUKI_SOUNDS {
            let file = URL(fileURLWithPath: "Resources/Sounds/\(sound).wav")
            #expect(NSSound(contentsOf: file, byReference: true) != nil, "\(sound)")
        }
        #expect(SOUND_CHOICES.first == SILENT_SOUND)
        #expect(DEFAULT_NOTIFICATION_SOUND == "Menuki")
        #expect(MENUKI_SOUNDS.contains(DEFAULT_NOTIFICATION_SOUND))
    }

    @Test("A saved sound the user added loads; one whose file is gone falls back to the default")
    func savedCustomSound() {
        withDefaults { defaults in
            defaults.set("Mechanical", forKey: NOTIFICATION_SOUND_KEY)
            #expect(NotificationPreferences.load(from: defaults, knows: { $0 == "Mechanical" }).sound == "Mechanical")
            #expect(NotificationPreferences.load(from: defaults, knows: { _ in false }).sound == "Menuki")
        }
    }
}

@Suite("Your own sounds")
struct SoundLibraryTests {
    /// A real, playable WAV file: `seconds` of silence at 8 kHz, 16-bit mono.
    private func wav(_ name: String, seconds: Double = 0.2, in folder: TempFolder) throws -> URL {
        let samples = Int(8_000 * seconds)
        var data = Data()
        func append<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        data.append(contentsOf: Array("RIFF".utf8)); append(UInt32(36 + samples * 2))
        data.append(contentsOf: Array("WAVEfmt ".utf8)); append(UInt32(16)); append(UInt16(1)); append(UInt16(1))
        append(UInt32(8_000)); append(UInt32(16_000)); append(UInt16(2)); append(UInt16(16))
        data.append(contentsOf: Array("data".utf8)); append(UInt32(samples * 2))
        data.append(Data(count: samples * 2))
        let file = folder.url.appendingPathComponent("picked/\(name)")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: file)
        return file
    }

    @Test("An added sound is copied in, listed under its file's name, and offered after the built-in ones")
    func addSound() throws {
        let folder = try TempFolder()
        let library = SoundLibrary(folder: folder.url.appendingPathComponent("Sounds"))
        let name = try library.add(from: try wav("Mechanical.wav", in: folder))
        #expect(name == "Mechanical")
        #expect(library.customSounds == ["Mechanical"])
        #expect(library.contains("Mechanical"))
        #expect(library.choices == SOUND_CHOICES + ["Mechanical"])
        #expect(FileManager.default.fileExists(atPath: folder.url.appendingPathComponent("Sounds/Mechanical.wav").path))
        #expect(SoundLibrary(folder: folder.url.appendingPathComponent("Sounds")).customSounds == ["Mechanical"])
    }

    @Test("A name that's taken gets a number, so no sound is replaced", arguments: [
        ("Glass.wav", "Glass 2"), ("Thock.wav", "Thock 2"), ("None.wav", "None 2"), ("Menuki.wav", "Menuki 2"),
    ])
    func takenNames(file: String, expected: String) throws {
        let folder = try TempFolder()
        let library = SoundLibrary(folder: folder.url.appendingPathComponent("Sounds"))
        #expect(try library.add(from: try wav(file, in: folder)) == expected)
    }

    @Test("Adding the same file twice keeps both")
    func sameFileTwice() throws {
        let folder = try TempFolder()
        let library = SoundLibrary(folder: folder.url.appendingPathComponent("Sounds"))
        let file = try wav("Beep.wav", in: folder)
        #expect(try library.add(from: file) == "Beep")
        #expect(try library.add(from: file) == "Beep 2")
        #expect(library.customSounds == ["Beep", "Beep 2"])
    }

    @Test("Files that aren't sounds are refused, and nothing is copied")
    func notAudio() throws {
        let folder = try TempFolder()
        let library = SoundLibrary(folder: folder.url.appendingPathComponent("Sounds"))
        let text = try folder.write("not a sound", to: "picked/notes.wav")
        #expect(throws: SoundImportError.notAudio) { try library.add(from: text) }
        let image = try folder.write("still not a sound", to: "picked/photo.png")
        #expect(throws: SoundImportError.notAudio) { try library.add(from: image) }
        #expect(library.customSounds.isEmpty)
    }

    @Test("Sounds longer than 10 seconds are refused, with their length in the message")
    func tooLong() throws {
        let folder = try TempFolder()
        let library = SoundLibrary(folder: folder.url.appendingPathComponent("Sounds"))
        #expect(throws: SoundImportError.tooLong(seconds: 12)) { try library.add(from: try wav("Song.wav", seconds: 11.5, in: folder)) }
        #expect(try library.add(from: try wav("Short.wav", seconds: 10, in: folder)) == "Short")
    }
}

@Suite("News about Menuki")
struct AppNoticeTests {
    @Test("Each version and each year's gift is announced once, and neither silences the other")
    func oncePerEdition() throws {
        let name = "menuki-notices-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(!AppNotice.update(to: "0.8.0").isPosted(in: defaults))
        AppNotice.update(to: "0.8.0").markPosted(in: defaults)
        #expect(AppNotice.update(to: "0.8.0").isPosted(in: defaults))
        #expect(!AppNotice.update(to: "0.8.1").isPosted(in: defaults))
        let christmas = instant("2026-12-25T12:00:00-05:00"), nextChristmas = instant("2027-12-25T12:00:00-05:00")
        #expect(!AppNotice.gift(for: .christmas, on: christmas).isPosted(in: defaults))
        AppNotice.gift(for: .christmas, on: christmas).markPosted(in: defaults)
        #expect(AppNotice.gift(for: .christmas, on: christmas).isPosted(in: defaults))
        #expect(!AppNotice.gift(for: .christmas, on: nextChristmas).isPosted(in: defaults))
        #expect(AppNotice.update(to: "0.8.0").isPosted(in: defaults))
    }
}
