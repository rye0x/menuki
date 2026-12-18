import AppKit

let NOTIFICATIONS_ENABLED_KEY = "notificationsEnabled"
let NOTIFY_WARN_AT_KEY = "notifyWarnAtPercent"
let NOTIFY_RESETS_KEY = "notifyOnReset"
let NOTIFICATION_SOUND_KEY = "notificationSound"

let WARN_AT_CHOICES = [50, 75, 90]
let DEFAULT_WARN_AT_PERCENT = 90
let DEFAULT_NOTIFICATION_SOUND = "Glass"
/// The sound name that plays nothing.
let SILENT_SOUND = "None"
/// The sounds that ship with every Mac, in /System/Library/Sounds.
let SYSTEM_SOUNDS = ["Basso", "Blow", "Bottle", "Frog", "Funk", "Glass", "Hero", "Morse",
                     "Ping", "Pop", "Purr", "Sosumi", "Submarine", "Tink"]
let SOUND_CHOICES = [SILENT_SOUND] + SYSTEM_SOUNDS

/// What the Notifications page saves. Every account uses `sound` unless it picks its own.
struct NotificationPreferences: Equatable {
    var isEnabled = true
    var warnAtPercent = DEFAULT_WARN_AT_PERCENT
    var notifiesResets = true
    var sound = DEFAULT_NOTIFICATION_SOUND

    static func load(from defaults: UserDefaults = .standard) -> NotificationPreferences {
        var preferences = NotificationPreferences()
        if let isEnabled = defaults.object(forKey: NOTIFICATIONS_ENABLED_KEY) as? Bool { preferences.isEnabled = isEnabled }
        if let warnAt = defaults.object(forKey: NOTIFY_WARN_AT_KEY) as? Int, WARN_AT_CHOICES.contains(warnAt) {
            preferences.warnAtPercent = warnAt
        }
        if let notifiesResets = defaults.object(forKey: NOTIFY_RESETS_KEY) as? Bool { preferences.notifiesResets = notifiesResets }
        if let sound = defaults.string(forKey: NOTIFICATION_SOUND_KEY), SOUND_CHOICES.contains(sound) { preferences.sound = sound }
        return preferences
    }

    /// The account's own sound when it has one this Mac knows, otherwise the default.
    func sound(for account: AccountConfig) -> String {
        guard let own = account.notificationSound, SOUND_CHOICES.contains(own) else { return sound }
        return own
    }
}

func playSound(named name: String) {
    guard name != SILENT_SOUND else { return }
    NSSound(named: NSSound.Name(name))?.play()
}
